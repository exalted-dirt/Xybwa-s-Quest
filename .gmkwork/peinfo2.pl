#!/usr/bin/perl
# peinfo2.pl - PE header + dependency facts, safe for PE32 and PE32+.
# usage: perl peinfo2.pl <pe-file> [...]
use strict; use warnings;

my $U32 = 0xffffffff;

for my $path (@ARGV) {
  print "\n===================== $path\n";
  open(my $fh, '<:raw', $path) or do { print "  cannot open: $!\n"; next; };
  local $/; my $d = <$fh>; close $fh;
  my $n = length $d;

  my $u8  = sub { my $o=shift; return 0 if $o<0 || $o+1>$n; unpack('C', substr($d,$o,1)) };
  my $u16 = sub { my $o=shift; return 0 if $o<0 || $o+2>$n; unpack('v', substr($d,$o,2)) };
  my $u32 = sub { my $o=shift; return 0 if $o<0 || $o+4>$n; unpack('V', substr($d,$o,4)) };

  if (substr($d,0,2) ne 'MZ') { print "  NOT a PE (no MZ)\n"; next; }
  my $pe = $u32->(0x3c);
  if (substr($d,$pe,4) ne "PE\0\0") { print "  NOT a PE (no signature)\n"; next; }

  my $machine = $u16->($pe+4);
  my $nsec    = $u16->($pe+6);
  my $stamp   = $u32->($pe+8);
  my $chars   = $u16->($pe+22);
  my $opt     = $pe + 24;
  my $optmagic = $u16->($opt);
  my $plus    = ($optmagic == 0x020b);
  my %mach = (0x014c=>'i386 (32-bit)', 0x8664=>'AMD64 (64-bit)', 0xaa64=>'ARM64');
  my %subn = (1=>'NATIVE', 2=>'WINDOWS GUI', 3=>'WINDOWS CONSOLE');

  printf "  %s, %s\n", $mach{$machine}//sprintf('machine 0x%04x',$machine), $plus ? 'PE32+' : 'PE32';
  printf "  built        %s%s\n", gmtime($stamp), ($stamp > time+86400*365) ? '  (implausible date)' : '';
  printf "  linker       %d.%d\n", $u8->($opt+2), $u8->($opt+3);
  printf "  min OS       %d.%d   subsystem ver %d.%d   image ver %d.%d\n",
    $u16->($opt+40), $u16->($opt+42), $u16->($opt+48), $u16->($opt+50), $u16->($opt+44), $u16->($opt+46);
  my $ss = $u16->($opt+68);
  printf "  subsystem    %d %s\n", $ss, $subn{$ss}//'?';
  my $dllch = $u16->($opt+70);
  printf "  dll flags    0x%04x  %s%s%s\n", $dllch,
    ($dllch & 0x0040 ? 'DYNAMICBASE ' : 'FIXED-BASE '),
    ($dllch & 0x0100 ? 'NX-COMPAT ' : ''),
    ($dllch & 0x0080 ? 'HIGH-ENTROPY-VA' : '');
  printf "  image base   0x%x\n", $plus ? ($u32->($opt+28) + $u32->($opt+32)*4294967296) : $u32->($opt+28);

  # section table
  my @secs;
  my $secbase = $opt + $u16->($pe+20);   # SizeOfOptionalHeader lives in the COFF header
  for my $i (0..$nsec-1) {
    my $o = $secbase + 40*$i;
    my $nm = substr($d,$o,8); $nm =~ s/\0.*//s;
    push @secs, { name=>$nm, vsz=>$u32->($o+8), va=>$u32->($o+12), rsz=>$u32->($o+16), raw=>$u32->($o+20) };
  }
  my $rva2off = sub {
    my $rva = shift;
    for my $s (@secs) {
      return $s->{raw} + ($rva - $s->{va}) if $rva >= $s->{va} && $rva < $s->{va} + $s->{vsz};
    }
    return undef;
  };
  my $cstr = sub {
    my ($off,$max) = @_; $max ||= 200;
    return '' unless defined $off && $off >= 0 && $off < $n;
    my $s = substr($d,$off,$max); $s =~ s/\0.*//s; $s =~ s/[^\x20-\x7e]//g; return $s;
  };

  my $ndir = $u32->($opt + ($plus ? 108 : 92));
  my $dir  = $opt + ($plus ? 112 : 96);
  my $clr_rva = $ndir > 14 ? $u32->($dir + 14*8) : 0;
  if ($clr_rva) {
    my $o = $rva2off->($clr_rva);
    if (defined $o) {
      # IMAGE_COR20_HEADER: cb, MajorRuntimeVersion, MinorRuntimeVersion, MetaData RVA/Size
      printf "  CLR HEADER   yes - .NET assembly, runtime metadata %d.%d\n", $u16->($o+4), $u16->($o+6);
      my $md = $rva2off->($u32->($o+8));
      if (defined $md) {
        my $ver = $cstr->($md+16, 64);
        printf "  metadata ver '%s'\n", $ver if $ver;
      }
      printf "  CLR flags    0x%08x%s%s\n", $u32->($o+16),
        ($u32->($o+16) & 1 ? ' [ILONLY]' : ' [needs a specific CPU]'),
        ($u32->($o+16) & 2 ? ' [32BITREQUIRED]' : '');
    }
  } else {
    print "  CLR HEADER   none - native code\n";
  }

  # imports
  my $imp_rva = $u32->($dir + 1*8);
  if ($imp_rva) {
    my $o = $rva2off->($imp_rva);
    print "  IMPORTS\n" if defined $o;
    for my $i (0..63) {
      last unless defined $o;
      my $e = $o + 20*$i;
      my $oft = $u32->($e);
      my $nmr = $u32->($e+12);
      last unless $nmr;
      printf "    %s\n", $cstr->($rva2off->($nmr));
    }
  } else {
    print "  IMPORTS      none declared\n";
  }

  # runtime-ish strings
  my %seen; my @hits;
  while ($d =~ /([\x20-\x7e]{6,80})/g) {
    my $s = $1;
    next unless $s =~ /(v[24]\.\d\.\d{4,5}|mscoree|OgreMain|RenderSystem|ogre\.cfg|plugins\.cfg|\.d3d9|opengl32|MSVCR\d+|MSVCP\d+|mfc\d+|Script|Scintilla|\.an8|Cre8or|KJX)/;
    next if $seen{$s}++;
    push @hits, $s;
    last if @hits >= 22;
  }
  print "  NOTABLE STRINGS\n" if @hits;
  print "    $_\n" for @hits;
}
