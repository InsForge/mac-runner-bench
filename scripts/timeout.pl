#!/usr/bin/perl
# timeout.pl SECONDS CMD [ARGS...]: run CMD; if it is still running after SECONDS, kill it
# (SIGKILL) and exit 124, like GNU timeout. macOS ships no timeout command.
use strict;
use warnings;

my $t = shift;
die "usage: timeout.pl SECONDS CMD [ARGS...]\n" unless defined $t && $t =~ /^\d+$/ && @ARGV;
my $pid = fork;
die "fork: $!\n" unless defined $pid;
if ($pid == 0) {
    exec { $ARGV[0] } @ARGV or do { warn "exec $ARGV[0]: $!\n"; exit 127 };
}
local $SIG{ALRM} = sub { kill 'KILL', $pid; waitpid $pid, 0; exit 124 };
alarm $t;
waitpid $pid, 0;
alarm 0;
exit($? & 127 ? 128 + ($? & 127) : $? >> 8);
