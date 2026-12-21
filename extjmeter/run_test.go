package extjmeter

import (
	"context"
	"testing"
	"time"

	"github.com/steadybit/extension-kit/extcmd"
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

	got := secretArgs.Join(command)

	assert.Equal(t, "jmeter --nongui --testfile test.jmx --logfile /tmp/result.jtl -Djmeter.save.saveservice.output_format=xml "+
		"--jmeterproperty password=*** -J token=*** -Japikey=*** -Gglobal=*** --systemproperty sys=*** -D", got)
	assert.Equal(t, []string{"secret", "a=b", "secret", "secret", "secret"}, secretArgs.Values(command))
	assert.Equal(t, "password=secret", command[8], "the command itself is unchanged")
}

func TestJmeterOutputHidesPropertyValues(t *testing.T) {
	// stands in for a test plan that logs a property; sh ignores the arguments after the script
	state := &JmeterLoadTestRunState{
		Command: []string{"sh", "-c", `echo "Authorization: Bearer s3cr3t-token"; echo "format xml"`,
			"-Djmeter.save.saveservice.output_format=xml", "--jmeterproperty", "token=s3cr3t-token"},
	}
	action := &JmeterLoadTestRunAction{}

	_, err := action.Start(context.Background(), state)
	require.NoError(t, err)
	t.Cleanup(func() { extcmd.RemoveCmdState(state.CmdStateID) })

	var lines []string
	require.Eventually(t, func() bool {
		result, err := action.Status(context.Background(), state)
		require.NoError(t, err)
		for _, m := range *result.Messages {
			lines = append(lines, m.Message)
		}
		return result.Completed
	}, 5*time.Second, 50*time.Millisecond)

	assert.Equal(t, []string{"Authorization: Bearer ***", "format xml"}, lines)
}
