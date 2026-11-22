#!/usr/bin/perl
# set32bit.pl - set COMIMAGE_FLAGS_32BITREQUIRED (0x2) in a .NET assembly's COR20 header,
# so the CLR runs it as a 32-bit process on 64-bit Windows (lets it load x86 native DLLs).
# usage: perl set32bit.pl <in.exe> <out.exe>
use strict; use warnings;

my ($in, $out) = @ARGV;
die "usage: set32bit.pl <in.exe> <out.exe>\n" unless $in && $out;

open(my $fh, '<:raw', $in) or die "cannot open $in: $!\n";
local $/; my $d = <$fh>; close $fh;
my $n = length $d;

sub u16 { my $o=shift; return 0 if $o+2>$n; unpack('v', substr($d,$o,2)) }
sub u32 { my $o=shift; return 0 if $o+4>$n; unpack('V', substr($d,$o,4)) }

die "not MZ\n" unless substr($d,0,2) eq 'MZ';
my $pe = u32(0x3c);
die "not PE\n" unless substr($d,$pe,4) eq "PE\0\0";
my $opt = $pe+24;
my $plus = (u16($opt) == 0x020b);
my $nsec = u16($pe+6);
my $secbase = $opt + u16($pe+20);
my @sec;
for my $i (0..$nsec-1) {
  my $o = $secbase + 40*$i;
  push @sec, { va=>u32($o+12), vsz=>u32($o+8), raw=>u32($o+20) };
}
sub rva2off {
  my $rva = shift;
  for my $s (@sec) {
    return $s->{raw} + ($rva - $s->{va}) if $rva >= $s->{va} && $rva < $s->{va} + $s->{vsz};
  }
  return undef;
}

my $dir = $opt + ($plus ? 112 : 96);
my $clr_rva = u32($dir + 14*8);
die "no CLR header - not a .NET assembly\n" unless $clr_rva;
my $c = rva2off($clr_rva);
die "cannot map CLR header\n" unless defined $c;

my $flags = u32($c+16);
printf "flags before  0x%08x  %s%s\n", $flags,
  ($flags & 1 ? 'ILONLY ' : ''), ($flags & 2 ? '32BITREQUIRED ' : 'no-32BITREQUIRED ');
if ($flags & 2) { print "already 32-bit-required; nothing to do\n"; }
else {
  my $new = $flags | 0x2;
  substr($d, $c+16, 4) = pack('V', $new);
  printf "flags after   0x%08x\n", $new;
  open(my $oh, '>:raw', $out) or die "cannot write $out: $!\n";
  print $oh $d; close $oh;
  printf "wrote %s (%d bytes)\n", $out, -s $out;
}
