/*
 * Copyright 2023 steadybit GmbH. All rights reserved.
 */

package extjmeter

import (
	"context"
	"fmt"
	"github.com/antchfx/xmlquery"
	"github.com/google/uuid"
	"github.com/rs/zerolog/log"
	"github.com/steadybit/action-kit/go/action_kit_api/v2"
	"github.com/steadybit/action-kit/go/action_kit_sdk"
	"github.com/steadybit/extension-jmeter/config"
	extension_kit "github.com/steadybit/extension-kit"
	"github.com/steadybit/extension-kit/extbuild"
	"github.com/steadybit/extension-kit/extcmd"
	"github.com/steadybit/extension-kit/extconversion"
	"github.com/steadybit/extension-kit/extfile"
	"github.com/steadybit/extension-kit/extutil"
	"os"
	"os/exec"
	"slices"
	"strings"
	"time"
)

type JmeterLoadTestRunAction struct{}

type JmeterLoadTestRunState struct {
	Command     []string  `json:"command"`
	Pid         int       `json:"pid"`
	CmdStateID  string    `json:"cmdStateId"`
	ExecutionId uuid.UUID `json:"executionId"`
}

// Make sure action implements all required interfaces
var (
	_ action_kit_sdk.Action[JmeterLoadTestRunState]           = (*JmeterLoadTestRunAction)(nil)
	_ action_kit_sdk.ActionWithStatus[JmeterLoadTestRunState] = (*JmeterLoadTestRunAction)(nil)
	_ action_kit_sdk.ActionWithStop[JmeterLoadTestRunState]   = (*JmeterLoadTestRunAction)(nil)
)

func NewJmeterLoadTestRunAction() action_kit_sdk.Action[JmeterLoadTestRunState] {
	return &JmeterLoadTestRunAction{}
}

func (l *JmeterLoadTestRunAction) NewEmptyState() JmeterLoadTestRunState {
	return JmeterLoadTestRunState{}
}

func (l *JmeterLoadTestRunAction) Describe() action_kit_api.ActionDescription {
	description := action_kit_api.ActionDescription{
		Id:          actionId,
		Label:       "JMeter",
		Description: "Execute a JMeter load test.",
		Version:     extbuild.GetSemverVersionStringOrUnknown(),
		Icon:        new(actionIcon),
		Technology:  new("JMeter"),
		Kind:        action_kit_api.LoadTest,
		TimeControl: action_kit_api.TimeControlInternal,
		Hint: &action_kit_api.ActionHint{
			Content: "Load tests run in the JMeter extension that takes part in the experiment and use the resources of the system it is installed on.",
			Type:    action_kit_api.HintWarning,
		},
		Parameters: []action_kit_api.ActionParameter{
			{
				Name:        "file",
				Label:       "JMeter JMX file",
				Description: new("Upload your JMeter script."),
				Type:        action_kit_api.ActionParameterTypeFile,
				Required:    new(true),
				AcceptedFileTypes: new([]string{
					".jmx",
				}),
				Order: new(1),
			},
			{
				Name:        "parameter",
				Label:       "JMeter parameter",
				Description: new("Parameters will be accessible from your JMeter script by ${__P(FOOBAR)}."),
				Type:        action_kit_api.ActionParameterTypeKeyValue,
				Required:    new(false),
				Order:       new(2),
			},
		},
		Status: new(action_kit_api.MutatingEndpointReferenceWithCallInterval{
			CallInterval: new("5s"),
		}),
		Stop: new(action_kit_api.MutatingEndpointReference{}),
	}

	if config.Config.EnableLocationSelection {
		description.Parameters = append(description.Parameters, action_kit_api.ActionParameter{
			Name:  "-",
			Label: "Filter JMeter locations",
			Type:  action_kit_api.ActionParameterTypeTargetSelection,
			Order: new(3),
		})
		description.TargetSelection = new(action_kit_api.TargetSelection{
			TargetType: targetType,
			DefaultBlastRadius: new(action_kit_api.DefaultBlastRadius{
				Mode:  action_kit_api.DefaultBlastRadiusModeMaximum,
				Value: 1,
			}),
			MissingQuerySelection: extutil.Ptr(action_kit_api.MissingQuerySelectionIncludeAll),
		})
	}

	return description
}

type JMeterLoadTestRunConfig struct {
	Parameter []map[string]string
	File      string
}

func (l *JmeterLoadTestRunAction) Prepare(_ context.Context, state *JmeterLoadTestRunState, request action_kit_api.PrepareActionRequestBody) (*action_kit_api.PrepareResult, error) {
	var config JMeterLoadTestRunConfig
	if err := extconversion.Convert(request.Config, &config); err != nil {
		return nil, extension_kit.ToError("Failed to unmarshal the config", err)
	}
	logsamples := fmt.Sprintf("/tmp/steadybit/%v/result.jtl", request.ExecutionId) //Folder is managed by action_kit_sdk's file download handling
	logfile := fmt.Sprintf("/tmp/steadybit/%v/log.txt", request.ExecutionId)
	command := []string{
		"jmeter",
		"--nongui",
		"--testfile",
		config.File,
		"--logfile",
		logsamples,
		"--jmeterlogfile",
		logfile,
		"-Djmeter.save.saveservice.output_format=xml",
	}

	if config.Parameter != nil {
		for _, value := range config.Parameter {
			command = append(command, "--jmeterproperty")
			command = append(command, fmt.Sprintf("%s=%s", value["key"], value["value"]))
		}
	}

	state.ExecutionId = request.ExecutionId
	state.Command = command

	return nil, nil
}

// propertyFlags are the JMeter flags taking a "name=value" property as their next argument.
var propertyFlags = []string{"--jmeterproperty", "-J", "--globalproperty", "-G", "--systemproperty", "-D"}

// maskedCommand joins the command for logging, with the values of properties (--jmeterproperty k=v, -Jk=v, -Gk=v, -Dk=v
// and their long forms) replaced by ***, as they may carry secrets. Only for logging, the executed command is unchanged.
func maskedCommand(command []string) string {
	masked := slices.Clone(command)
	for i, arg := range masked {
		key, _, found := strings.Cut(arg, "=")
		if !found {
			continue
		}
		if i > 0 && slices.Contains(propertyFlags, masked[i-1]) {
			masked[i] = key + "=***"
		} else if len(key) > 2 && (strings.HasPrefix(key, "-J") || strings.HasPrefix(key, "-G") || strings.HasPrefix(key, "-D")) {
			masked[i] = key + "=***"
		}
	}
	return strings.Join(masked, " ")
}

func (l *JmeterLoadTestRunAction) Start(_ context.Context, state *JmeterLoadTestRunState) (*action_kit_api.StartResult, error) {
	log.Info().Msgf("Starting JMeter load test with command: %s", maskedCommand(state.Command))
	cmd := exec.Command(state.Command[0], state.Command[1:]...)
	cmdState := extcmd.NewCmdState(cmd)
	state.CmdStateID = cmdState.Id
	err := cmd.Start()
	if err != nil {
		return nil, extension_kit.ToError("Failed to start command", err)
	}

	state.Pid = cmd.Process.Pid
	go func() {
		cmdErr := cmdState.Wait()
		if cmdErr != nil {
			log.Error().Msgf("Failed to execute jmeter: %s", cmdErr)
		}
	}()
	log.Info().Msgf("Started load test.")

	state.Command = nil
	return nil, nil
}

func (l *JmeterLoadTestRunAction) Status(_ context.Context, state *JmeterLoadTestRunState) (*action_kit_api.StatusResult, error) {
	log.Debug().Msgf("Checking JMeter status for %d\n", state.Pid)

	cmdState, err := extcmd.GetCmdState(state.CmdStateID)
	if err != nil {
		return nil, extension_kit.ToError("Failed to find command state", err)
	}

	var result action_kit_api.StatusResult

	// check if jmeter is still running
	exitCode := cmdState.ExitCode()
	stdOut := cmdState.GetLines(false)
	stdOutToLog(stdOut)
	if exitCode == -1 {
		log.Debug().Msgf("JMeter is still running")
		result.Completed = false
	} else if exitCode == 0 {
		log.Info().Msgf("JMeter run completed successfully")
		result.Completed = true
	} else {
		title := fmt.Sprintf("JMeter run failed with exit code %d", exitCode)
		result.Completed = true
		result.Error = &action_kit_api.ActionKitError{
			Status: extutil.Ptr(action_kit_api.Errored),
			Title:  title,
		}
	}

	messages := stdOutToMessages(stdOut)
	log.Debug().Msgf("Returning %d messages", len(messages))

	result.Messages = new(messages)
	return &result, nil
}

func (l *JmeterLoadTestRunAction) Stop(_ context.Context, state *JmeterLoadTestRunState) (*action_kit_api.StopResult, error) {
	if state.CmdStateID == "" {
		log.Info().Msg("JMeter not yet started, nothing to stop.")
		return nil, nil
	}

	cmdState, err := extcmd.GetCmdState(state.CmdStateID)
	if err != nil {
		return nil, extension_kit.ToError("Failed to find command state", err)
	}
	extcmd.RemoveCmdState(state.CmdStateID)

	// JMeter finished by itself, before being stopped
	completed := cmdState.ExitCode() == 0

	// gracefully stop JMeter
	if err := exec.Command("stoptest.sh").Run(); err != nil {
		return nil, extension_kit.ToError("Failed to stop JMeter gracefully", err)
	}

	// kill JMeter if it is still running
	var pid = state.Pid
	process, err := os.FindProcess(pid)
	if err != nil {
		return nil, extension_kit.ToError("Failed to find process", err)
	}
	_ = process.Kill()

	// read Stout and Stderr and send it as Messages
	stdOut := cmdState.GetLines(true)
	stdOutToLog(stdOut)
	messages := stdOutToMessages(stdOut)

	// read return code and send it as Message
	exitCode := cmdState.ExitCode()
	if exitCode != 0 && exitCode != -1 {
		messages = append(messages, action_kit_api.Message{
			Level:   extutil.Ptr(action_kit_api.Error),
			Message: fmt.Sprintf("JMeter run failed with exit code %d", exitCode),
		})
	}

	artifacts := make([]action_kit_api.Artifact, 0)

	// check if log file exists and send it as artifact
	filename := fmt.Sprintf("/tmp/steadybit/%v/log.txt", state.ExecutionId)
	artifacts, err = appendFileArtifact(artifacts, filename, "$(experimentKey)_$(executionId)_log.txt")
	if err != nil {
		return nil, err
	}

	//wait until result file is written
	time.Sleep(1 * time.Second)
	resultFilename := fmt.Sprintf("/tmp/steadybit/%v/result.jtl", state.ExecutionId)
	if _, err := os.Stat(resultFilename); err == nil { // file exists
		content, err := extfile.File2Base64(resultFilename)
		if err != nil {
			return nil, err
		}
		artifacts = append(artifacts, action_kit_api.Artifact{
			Label: "$(experimentKey)_$(executionId)_result.jtl",
			Data:  content,
		})
	}

	resultFailure, warning := checkResults(resultFilename, completed)
	if warning != nil {
		messages = append(messages, *warning)
	}

	log.Debug().Msgf("Returning %d messages", len(messages))
	return &action_kit_api.StopResult{
		Artifacts: new(artifacts),
		Messages:  new(messages),
		Error:     resultFailure,
	}, nil
}

// checkResults checks the JMeter result file for assertion failures and for runs without any sample. completed tells
// whether JMeter finished by itself: without samples, that is an error, while a run stopped early only gets a warning.
func checkResults(resultFilename string, completed bool) (*action_kit_api.ActionKitError, *action_kit_api.Message) {
	samples, failures, err := parseResultFile(resultFilename)
	if err != nil {
		log.Warn().Err(err).Msg("Failed to parse result file.")
		return nil, nil
	}
	if failures > 0 {
		return &action_kit_api.ActionKitError{
			Status: extutil.Ptr(action_kit_api.Failed),
			Title:  fmt.Sprintf("%d assertion failures found", failures),
		}, nil
	}
	if samples > 0 {
		return nil, nil
	}

	if completed {
		// e.g. a script failing to compile kills the JMeter threads before any sample, while JMeter still exits with 0
		return &action_kit_api.ActionKitError{
			Status: extutil.Ptr(action_kit_api.Errored),
			Title:  "JMeter did not run any samples",
			Detail: extutil.Ptr("Check the JMeter log for errors."),
		}, nil
	}
	return nil, &action_kit_api.Message{
		Level:   extutil.Ptr(action_kit_api.Warn),
		Message: "The result file has no samples. JMeter may have been stopped before writing them.",
	}
}

// parseResultFile returns the number of samples and of assertion failures in the JMeter result file (XML format).
// A missing or empty file has no samples.
func parseResultFile(filename string) (samples int, failures int, err error) {
	resultFile, err := os.Open(filename)
	if os.IsNotExist(err) {
		return 0, 0, nil
	} else if err != nil {
		return 0, 0, err
	}
	defer func(f *os.File) {
		err := f.Close()
		if err != nil {
			log.Error().Msgf("Failed to close file: %s", err)
		}
	}(resultFile)

	stats, err := resultFile.Stat()
	if err != nil {
		return 0, 0, err
	}
	if stats.Size() == 0 {
		log.Debug().Msg("Result file is empty.")
		return 0, 0, nil
	}

	resultXml, err := xmlquery.Parse(resultFile)
	if err != nil {
		return 0, 0, err
	}
	samples = len(xmlquery.Find(resultXml, "/testResults/*"))
	failures = len(xmlquery.Find(resultXml, "//failureMessage[not(*) and normalize-space(.)]"))
	return samples, failures, nil
}
