use strict; use warnings;
my $file = shift or die "usage: $0 <gmk>\n";
open(my $fh,'<:raw',$file) or die $!; my $raw = do{local $/;<$fh>}; close $fh;

sub swap_table { my $seed=shift; my $a=6+($seed%250); my $b=int($seed/250);
  my @t=(0..255); for my $i (1..10000){ my $j=1+(($i*$a+$b)%254); @t[$j,$j+1]=@t[$j+1,$j] }
  my @inv=(0)x256; $inv[$t[$_]]=$_ for 1..255; return \@inv }
my $bill=unpack('V',substr($raw,8,4)); my $fred=unpack('V',substr($raw,12,4));
my $p=16+$bill*4; my $seed=unpack('V',substr($raw,$p,4)); my $t=swap_table($seed);
$p += 4+$fred*4;
my @by=unpack('C*',$raw); my @o=@by[0..7]; push @o,$by[$p];
for (my $i=$p+1;$i<@by;$i++){ push @o,($t->[$by[$i]]-$i)&255 }
my $gm=pack('C*',@o); my $len=length $gm;
(my $safe=$file) =~ s/\.gmk$//; $safe =~ s/[^A-Za-z0-9]+/_/g;
my $i32 = sub { return -1 if $_[0]<0 || $_[0]+4>$len; unpack('V',substr($gm,$_[0],4)) };
my @order = qw(Sounds Sprites Backgrounds Paths Scripts Fonts Timelines Objects Rooms);

sub walk {
  my $sec = shift;
  my $pos = $sec; my %s;
  for my $type (@order) {
    return undef if $pos + 8 > $len;
    my $v = unpack('V',substr($gm,$pos,4));
    my $c = unpack('V',substr($gm,$pos+4,4));
    return undef if $v < 400 || $v > 810 || $c > 2000;
    $pos += 8; my @items;
    for (1 .. $c) {
      return undef if $pos + 4 > $len;
      my $l = unpack('V',substr($gm,$pos,4));
      return undef if $l < 12 || $pos + 4 + $l > $len;
      push @items, substr($gm,$pos+4,$l); $pos += 4 + $l;
    }
    $s{$type} = { v => $v, items => \@items };
  }
  return { sections => \%s, end => $pos };
}

# anchor: a resource name = [ver][count][len][exists=1][namelen][name...]
my ($found, $at) = (undef, -1);
for (my $q = 40; $q < 400000; $q += 4) {
  my $ex = $i32->($q);
  next unless $ex == 0 || $ex == 1;
  my $nl = $i32->($q + 4);
  next unless $nl >= 4 && $nl <= 60;
  my $name = substr($gm, $q + 8, $nl);
  next unless $name =~ /^[\x21-\x7e][\x20-\x7e]*$/;
  next unless $i32->($q - 4) > $nl + 16;
  next unless $i32->($q - 8) >= 1 && $i32->($q - 8) <= 2000;
  next unless $i32->($q - 12) >= 400 && $i32->($q - 12) <= 810;
  my $r = walk($q - 12);
  next unless $r && @{ $r->{sections}{Rooms}{items} };
  $found = $r; $at = $q - 12; last;
}
die "no section chain found\n" unless $found;
my %sect = %{ $found->{sections} };

sub nm_of { my ($b,$off)=@_; return () if length($b) < $off+4;
  my $l = unpack('V',substr($b,$off,4));
  return () unless $l >= 0 && $l <= 80 && $off+4+$l <= length($b);
  my $s = substr($b,$off+4,$l);
  return () unless $s =~ /^[\x20-\x7e]*$/;
  return ($s, $off+4+$l) }

my @out;
push @out, "=== $file ===";
push @out, '';
push @out, sprintf("%-12s %8s  %s", 'SECTION','COUNT','RESOURCE VERSION');
for my $type (@order) { push @out, sprintf("%-12s %8d  %d", $type, scalar @{ $sect{$type}{items} }, $sect{$type}{v}) }

mkdir '.gmkwork/scripts' unless -d '.gmkwork/scripts';
for my $type (@order) {
  my $s = $sect{$type};
  push @out, '', sprintf("[%s]  %d", $type, scalar @{ $s->{items} });
  my $bad = 0;
  for my $b (@{ $s->{items} }) {
    my ($nm,$end) = nm_of($b,4);
    if (!defined $nm) { $bad++; next }
    if ($type eq 'Scripts') {
      my $co = $end + 4;
      my $cl = ($co+4 <= length $b) ? unpack('V',substr($b,$co,4)) : 0;
      my $code = ($cl && $co+4+$cl <= length $b) ? substr($b,$co+4,$cl) : '';
      $code =~ s/\r//g;
      push @out, sprintf("   %-28s %4d lines", $nm, scalar(split /\n/,$code));
      if ($code =~ /\S/) { my $sp=".gmkwork/scripts/$safe--$nm.gml"; if(open(my $sf,'>:raw',$sp)){ print $sf $code; close $sf } }
    } elsif ($type eq 'Rooms') {
      my $cl = unpack('V',substr($b,$end,4));
      my $cap = ($cl > 0 && $cl < 200) ? substr($b,$end+4,$cl) : "x";
      my ($w,$h);
      if ($cap =~ /^[\x20-\x7e]*$/) { $w = unpack('V',substr($b,$end+4+$cl,4)); $h = unpack('V',substr($b,$end+8+$cl,4)) }
      else { $w = unpack('V',substr($b,$end+4,4)); $h = unpack('V',substr($b,$end+8,4)) }
      push @out, sprintf("   %-28s %6d bytes  %dx%d", $nm, length $b, $w, $h);
    } elsif ($type eq 'Sprites') {
      my ($w,$h) = unpack('V2',substr($b,$end+4,8));
      push @out, sprintf("   %-28s %6d bytes  %dx%d", $nm, length $b, $w, $h);
    } else {
      push @out, sprintf("   %-28s %6d bytes", $nm, length $b);
    }
  }
  push @out, "   ($bad unnamed)" if $bad;
}
open(my $lf,'>',".gmkwork/$safe-listing.txt") or die $!;
print $lf join("\n",@out),"\n"; close $lf;
print join("\n",@out),"\n";
printf "\n-> .gmkwork/%s-listing.txt | %d script files | sections end at %d of %d\n",
  $safe, scalar(glob ".gmkwork/scripts/$safe--*.gml"), $found->{end}, $len;
