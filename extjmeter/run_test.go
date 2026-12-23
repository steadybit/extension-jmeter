package extjmeter

import (
	"os"
	"path/filepath"
	"testing"

	"github.com/steadybit/action-kit/go/action_kit_api/v2"
	"github.com/steadybit/extension-kit/extutil"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

func Test_maskedCommand(t *testing.T) {
	command := []string{
		"jmeter", "--nongui", "--testfile", "test.jmx", "--logfile", "/tmp/result.jtl",
		"-Djmeter.save.saveservice.output_format=xml",
		"--jmeterproperty", "password=secret",
		"-J", "token=a=b",
		"-Japikey=secret",
		"-Gglobal=secret",
		"--systemproperty", "sys=secret",
		"-D",
	}

	got := maskedCommand(command)

	assert.Equal(t, "jmeter --nongui --testfile test.jmx --logfile /tmp/result.jtl -Djmeter.save.saveservice.output_format=*** "+
		"--jmeterproperty password=*** -J token=*** -Japikey=*** -Gglobal=*** --systemproperty sys=*** -D", got)
	assert.Equal(t, "password=secret", command[8], "the command itself is unchanged")
}

const (
	noSamplesResult = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<testResults version=\"1.2\">\n\n</testResults>\n"
	samplesResult   = `<?xml version="1.0" encoding="UTF-8"?>
<testResults version="1.2">
<sample t="446" s="true" lb="Groovy check" rc="200" rm="OK"/>
<httpSample t="12" s="true" lb="Steadybit Website" rc="200" rm="OK">
  <httpSample t="5" s="true" lb="Redirect" rc="301"/>
</httpSample>
</testResults>
`
	failuresResult = `<?xml version="1.0" encoding="UTF-8"?>
<testResults version="1.2">
<httpSample t="12" s="false" lb="Steadybit Website" rc="200" rm="OK">
  <assertionResult><name>Response Assertion</name><failure>true</failure><error>false</error><failureMessage>Test failed</failureMessage></assertionResult>
</httpSample>
<httpSample t="12" s="true" lb="Steadybit Website" rc="200" rm="OK">
  <assertionResult><name>Response Assertion</name><failure>false</failure><error>false</error><failureMessage></failureMessage></assertionResult>
</httpSample>
</testResults>
`
	invalidResult = "<testResults><sample"
)

// writeResultFile writes content to a result file in a temp dir; with nil content, the file is missing.
func writeResultFile(t *testing.T, content *string) string {
	filename := filepath.Join(t.TempDir(), "result.jtl")
	if content != nil {
		require.NoError(t, os.WriteFile(filename, []byte(*content), 0o644))
	}
	return filename
}

func Test_parseResultFile(t *testing.T) {
	tests := []struct {
		name         string
		content      *string
		wantSamples  int
		wantFailures int
	}{
		{name: "missing file"},
		{name: "empty file", content: new("")},
		{
			name:    "no samples",
			content: new(noSamplesResult),
		},
		{
			name:        "samples",
			content:     new(samplesResult),
			wantSamples: 2,
		},
		{
			name:         "assertion failures",
			content:      new(failuresResult),
			wantSamples:  2,
			wantFailures: 1,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			samples, failures, err := parseResultFile(writeResultFile(t, tt.content))

			require.NoError(t, err)
			assert.Equal(t, tt.wantSamples, samples)
			assert.Equal(t, tt.wantFailures, failures)
		})
	}
}

func Test_parseResultFile_invalid(t *testing.T) {
	_, _, err := parseResultFile(writeResultFile(t, new(invalidResult)))

	assert.Error(t, err)
}

func Test_checkResults(t *testing.T) {
	noSamplesError := &action_kit_api.ActionKitError{
		Status: extutil.Ptr(action_kit_api.Errored),
		Title:  "JMeter did not run any samples",
		Detail: extutil.Ptr("Check the JMeter log for errors."),
	}
	noSamplesWarning := &action_kit_api.Message{
		Level:   extutil.Ptr(action_kit_api.Warn),
		Message: "The result file has no samples. JMeter may have been stopped before writing them.",
	}

	tests := []struct {
		name        string
		content     *string
		completed   bool
		wantError   *action_kit_api.ActionKitError
		wantWarning *action_kit_api.Message
	}{
		{name: "samples", content: new(samplesResult), completed: true},
		{
			name:      "assertion failures",
			content:   new(failuresResult),
			completed: true,
			wantError: &action_kit_api.ActionKitError{
				Status: extutil.Ptr(action_kit_api.Failed),
				Title:  "1 assertion failures found",
			},
		},
		{name: "no samples, completed", content: new(noSamplesResult), completed: true, wantError: noSamplesError},
		{name: "no samples, stopped", content: new(noSamplesResult), wantWarning: noSamplesWarning},
		{name: "missing file, completed", completed: true, wantError: noSamplesError},
		{name: "missing file, stopped", wantWarning: noSamplesWarning},
		{name: "empty file, completed", content: new(""), completed: true, wantError: noSamplesError},
		{name: "invalid file", content: new(invalidResult), completed: true},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			gotError, gotWarning := checkResults(writeResultFile(t, tt.content), tt.completed)

			assert.Equal(t, tt.wantError, gotError)
			assert.Equal(t, tt.wantWarning, gotWarning)
		})
	}
}
