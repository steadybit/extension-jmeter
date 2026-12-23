package extjmeter

import (
	"os"
	"path/filepath"
	"testing"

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
			content: new("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<testResults version=\"1.2\">\n\n</testResults>\n"),
		},
		{
			name: "samples",
			content: new(`<?xml version="1.0" encoding="UTF-8"?>
<testResults version="1.2">
<sample t="446" s="true" lb="Groovy check" rc="200" rm="OK"/>
<httpSample t="12" s="true" lb="Steadybit Website" rc="200" rm="OK">
  <httpSample t="5" s="true" lb="Redirect" rc="301"/>
</httpSample>
</testResults>
`),
			wantSamples: 2,
		},
		{
			name: "assertion failures",
			content: new(`<?xml version="1.0" encoding="UTF-8"?>
<testResults version="1.2">
<httpSample t="12" s="false" lb="Steadybit Website" rc="200" rm="OK">
  <assertionResult><name>Response Assertion</name><failure>true</failure><error>false</error><failureMessage>Test failed</failureMessage></assertionResult>
</httpSample>
<httpSample t="12" s="true" lb="Steadybit Website" rc="200" rm="OK">
  <assertionResult><name>Response Assertion</name><failure>false</failure><error>false</error><failureMessage></failureMessage></assertionResult>
</httpSample>
</testResults>
`),
			wantSamples:  2,
			wantFailures: 1,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			filename := filepath.Join(t.TempDir(), "result.jtl")
			if tt.content != nil {
				require.NoError(t, os.WriteFile(filename, []byte(*tt.content), 0o644))
			}

			samples, failures, err := parseResultFile(filename)

			require.NoError(t, err)
			assert.Equal(t, tt.wantSamples, samples)
			assert.Equal(t, tt.wantFailures, failures)
		})
	}
}

func Test_parseResultFile_invalid(t *testing.T) {
	filename := filepath.Join(t.TempDir(), "result.jtl")
	require.NoError(t, os.WriteFile(filename, []byte("<testResults><sample"), 0o644))

	_, _, err := parseResultFile(filename)

	assert.Error(t, err)
}
