#!/usr/bin/perl
# strs.pl - pull ASCII and UTF-16LE strings (so .NET metadata strings show up too).
# usage: perl strs.pl <file> [regex-filter]
use strict; use warnings;
my ($path, $filter) = @ARGV;
open(my $fh, '<:raw', $path) or die "cannot open $path: $!\n";
local $/; my $d = <$fh>; close $fh;
my %seen; my @out;

# ASCII
while ($d =~ /([\x20-\x7e]{4,120})/g) {
  my $s = $1; next if $s =~ /^\s+$/; next if $seen{$s}++; push @out, "A| $s";
}
# UTF-16LE  (every other byte zero)
while ($d =~ /((?:[\x20-\x7e]\x00){4,120})/g) {
  my $s = $1; $s =~ s/\x00//g; next if $seen{"U|$s"}++; push @out, "U| $s";
}

if (defined $filter && length $filter) {
  my $re = eval { qr/$filter/i };
  die "bad filter regex: $@" unless $re;
  @out = grep { /$re/ } @out;
}
print "$_\n" for @out;
