#!/usr/bin/perl
# peinfo.pl - dump PE header facts + imported DLL/function names from a Windows exe/dll.
# usage: perl peinfo.pl <file.exe> [--imports] [--strings]
use strict; use warnings;

my $path = shift or die "usage: peinfo.pl <pe-file> [--imports] [--strings]\n";
my $want_imports = grep { $_ eq '--imports' } @ARGV;
my $want_strings = grep { $_ eq '--strings' } @ARGV;

open(my $fh, '<:raw', $path) or die "cannot open $path: $!\n";
local $/; my $d = <$fh>; close $fh;
my $n = length $d;

sub u8  { my ($o)=@_; return 0 if $o<0 || $o+1>$n; return unpack('C', substr($d,$o,1)); }
sub u16 { my ($o)=@_; return 0 if $o<0 || $o+2>$n; return unpack('v', substr($d,$o,2)); }
sub u32 { my ($o)=@_; return 0 if $o<0 || $o+4>$n; return unpack('V', substr($d,$o,4)); }
sub u64 { my ($o)=@_; my ($lo,$hi)=(u32($o),u32($o+4)); return $hi*4294967296+$lo; }

die "not a PE file (no MZ)\n" unless substr($d,0,2) eq 'MZ';
my $pe = u32(0x3c);
die "not a PE file (no PE\\0\\0)\n" unless substr($d,$pe,4) eq "PE\0\0";

my $machine = u16($pe+4);
my $nsec    = u16($pe+6);
my $stamp   = u32($pe+8);
my $symptr  = u32($pe+12);
my $nsyms   = u32($pe+16);
my $optsz   = u16($pe+20);
my $chars   = u16($pe+22);

my %mach = (0x014c=>'i386 (32-bit x86)', 0x8664=>'AMD64 (x64)', 0x01c0=>'ARM', 0xaa64=>'ARM64');
printf "FILE          %s\n", $path;
printf "SIZE          %d bytes\n", $n;
printf "MACHINE       0x%04x  %s\n", $machine, $mach{$machine} // 'unknown';
printf "SECTIONS      %d\n", $nsec;
printf "TIMESTAMP     0x%08x %s", $stamp, scalar(gmtime($stamp));
printf "  (%s)\n", ($stamp > time + 86400*365) ? 'NOT a real date' : '';
printf "CHARACTERISTICS 0x%04x%s%s\n", $chars,
  ($chars & 0x2000 ? ' [DLL]' : ' [EXE]'),
  ($chars & 0x0002 ? ' [EXECUTABLE]' : '');

my $opt = $pe + 24;
my $magic = u16($opt);
my $pe32plus = ($magic == 0x020b);
printf "OPT HEADER    0x%04x  %s\n", $magic, $pe32plus ? 'PE32+ (64-bit)' : ($magic==0x010b ? 'PE32 (32-bit)' : 'unknown');
printf "LINKER VER    %d.%d\n", u8($opt+2), u8($opt+3);
printf "CODE SIZE     %d\n", u32($opt+4);
printf "ENTRY RVA     0x%08x\n", u32($opt+16);
my $imagebase = $pe32plus ? u64($opt+24) : u32($opt+28);
printf "IMAGE BASE    0x%x\n", $imagebase;
printf "OS VERSION    %d.%d\n", u16($opt+40), u16($opt+42);
printf "IMAGE VERSION %d.%d\n", u16($opt+44), u16($opt+46);
printf "SUBSYS VERSION %d.%d\n", u16($opt+48), u16($opt+50);
my $subsys = u16($opt+68);
my %sub = (1=>'NATIVE (drivers)', 2=>'WINDOWS GUI', 3=>'WINDOWS CONSOLE');
printf "SUBSYSTEM     %d  %s\n", $subsys, $sub[$subsys] // 'unknown';
printf "DLL FLAGS     0x%04x%s\n", u16($opt+70), (u16($opt+70) & 0x0040 ? ' [DYNAMIC BASE]' : ' [FIXED BASE - wants its preferred address]');
my $ndirs = u32($opt + ($pe32plus ? 108 : 92));
printf "DATA DIRS     %d\n", $ndirs;

# section table
my $sec = $opt + $optsz;
my %secs;
for my $i (0..$nsec-1) {
  my $o = $sec + 40*$i;
  my $name = substr($d,$o,8); $name =~ s/\0.*//s;
  my $vsz=u32($o+8); my $va=u32($o+12); my $rsz=u32($o+16); my $rp=u32($o+20); my $sc=u32($o+36);
  $secs{$name} = {va=>$va, vsz=>$vsz, raw=>$rp, rsz=>$rsz, ch=>$sc};
  if ($want_strings) {}
  printf "  SEC %-8s va=0x%08x vsz=%-9d raw=%-9d size=%-9d%s\n", ".$name", $va, $vsz, $rp, $rsz,
    ($sc & 0x20000000 ? ' [EXEC]' : '').($sc & 0x80000000 ? ' [WRITE]' : '');
}

sub rva_to_off {
  my ($rva) = @_;
  for my $k (keys %secs) {
    my $s = $secs{$k};
    if ($rva >= $s->{va} && $rva < $s->{va} + $s->{vsz}) {
      return $s->{raw} + ($rva - $s->{va});
    }
  }
  return undef;
}
sub cstr_at {
  my ($off, $max) = @_; $max ||= 256;
  return '' if !defined $off || $off >= $n;
  my $s = substr($d, $off, $max);
  $s =~ s/\0.*//s;
  $s =~ s/[^\x20-\x7e]//g;
  return $s;
}

if ($want_imports) {
  my $dir_off = $opt + ($pe32plus ? 112 : 96);
  my $imp_rva = u32($dir_off + 8);   # import directory is entry 1
  my $delay_rva = u32($dir_off + 13*8); # delay import, entry 13
  for my $kind (['IMPORT', $imp_rva], ['DELAY', $delay_rva]) {
    my ($label, $rva) = @$kind;
    next unless $rva;
    my $off = rva_to_off($rva) // next;
    print "\n$label TABLE\n";
    for my $i (0..63) {
      my $e = $off + 20*$i;
      my $oft = u32($e);       # original first thunk (names)
      my $nameRva = u32($e+12);
      my $ft = u32($e+16);
      last unless $nameRva || $ft;
      my $dll = cstr_at(rva_to_off($nameRva) // -1);
      printf "  %-24s", $dll;
      if ($want_imports && $oft) {
        my $toff = rva_to_off($oft);
        my @fns;
        if (defined $toff) {
          for my $j (0..400) {
            my $t = $pe32plus ? u64($toff + 8*$j) : u32($toff + 4*$j);
            last unless $t;
            if ($t & ($pe32plus ? 0x8000000000000000 : 0x80000000)) {
              push @fns, sprintf('#%d', $t & 0xffff);
            } else {
              my $fo = rva_to_off($t & 0x7fffffff);
              my $nm = defined $fo ? cstr_at($fo+2, 128) : '';
              push @fns, $nm if $nm;
            }
            last if @fns > 60;
          }
        }
        print " ", join(' ', @fns) if @fns;
      }
      print "\n";
    }
  }
}

if ($want_strings) {
  print "\nSTRINGS (grepped for GL / dll / error / version noise)\n";
  my %seen;
  while ($d =~ /([\x20-\x7e]{5,120})/g) {
    my $s = $1;
    next unless $s =~ /(gl[A-Z]\w+|wgl\w+|opengl|OpenGL|fbo|shader|GLSL|d3d|DirectX|\.dll|\.an8|Cre8or|cre8or|version|Version|failed|Failed|error|Error|unsupported|Unsupported|Windows|driver|Driver)/;
    next if $seen{$s}++;
    print "  $s\n";
  }
}
