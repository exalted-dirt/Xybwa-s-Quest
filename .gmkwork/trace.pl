use strict; use warnings;
my $file = shift;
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
our $pos=32;
sub ri { my $v=unpack('V',substr($gm,$pos,4)); $pos+=4; $v }
sub rd { my $v=unpack('d',substr($gm,$pos,8)); $pos+=8; $v }
sub rb { my ($l)=@_; my $s=substr($gm,$pos,$l); $pos+=$l; $s }
sub rs { rb(ri()) }
sub show { my ($tag)=@_; printf "  %-22s pos=%-8d next ints: %s\n", $tag, $pos,
  join(',', map { unpack('V',substr($gm,$pos+4*$_,4)) } 0..3) }
ri() for 1..14; show('after basics');
ri() for 1..6;  show('after keys');
ri(); ri();     show('after priority/freeze');
my $lpb=ri(); printf "  LPB=%d\n",$lpb;
if ($lpb==2){ for (1..2){ my $k=ri(); if($k!=-1){ my $n=ri(); rb($n) } } }
my $own=ri(); printf "  own image=%d\n",$own;
if ($own){ my $k=ri(); if($k!=-1){ my $n=ri(); rb($n) } }
ri() for 1..3; show('before icon');
my $isz=ri(); printf "  icon size=%d at %d\n",$isz,$pos; rb($isz); show('after icon');
ri() for 1..4;
my $author=rs(); my $version=rs(); rd(); my $information=rs();
printf "  author='%s' version='%s' info=%d chars\n",$author,$version,length $information;
my $nc=ri(); printf "  constants=%d\n",$nc; rs() for 1..$nc;
my ($a,$b,$c,$d)=map{ri()}1..4; printf "  game ver %d.%d.%d.%d\n",$a,$b,$c,$d;
my $co=rs(); my $pr=rs(); my $cr=rs(); my $de=rs();
printf "  company='%s' product='%s'\n",$co,$pr;
show('sections start');
for my $type (qw(Sounds Sprites Backgrounds Paths Scripts Fonts Timelines Objects Rooms)) {
  my $v=ri(); my $cnt=ri();
  printf "[%s] ver=%d count=%d at %d\n",$type,$v,$cnt,$pos-8;
  for my $i (1..$cnt) {
    my $l=ri();
    if ($l<0 || $pos+$l>$len) {
      printf "  !! item %d length %d at %d (len %d) -- misaligned\n",$i,$l,$pos-4,$len;
      printf "  bytes there: %s\n", unpack('H*', substr($gm,$pos-8,32));
      exit;
    }
    rb($l);
  }
}
printf "sections OK, ended at %d; lastinstance=%d tiles=%d\n",$pos,ri(),ri();
