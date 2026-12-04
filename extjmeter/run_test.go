package extjmeter

import (
	"testing"

	"github.com/stretchr/testify/assert"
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
