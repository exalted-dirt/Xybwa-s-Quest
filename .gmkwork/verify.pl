use strict; use warnings;
my $f = shift;
open(my $fh,'<:raw',$f) or die $!; my $raw = do{local $/;<$fh>}; close $fh;
sub tbl { my $s=shift; my $a=6+($s%250); my $b=int($s/250);
  my @t=(0..255); for my $i (1..10000){ my $j=1+(($i*$a+$b)%254); @t[$j,$j+1]=@t[$j+1,$j] }
  my @inv=(0)x256; $inv[$t[$_]]=$_ for 1..255; return \@inv }
my @by = unpack('C*',$raw);
my $bill=unpack('V',substr($raw,8,4)); my $fred=unpack('V',substr($raw,12,4));
my $p=16+$bill*4; my $seed=unpack('V',substr($raw,$p,4)); my $t=tbl($seed);
$p += 4+$fred*4;
printf "Bill=%d Fred=%d seed=%d cipher starts at %d\n",$bill,$fred,$seed,$p;
for my $delta (0,1) {
  my @o; push @o,($t->[$by[$p]]-($p+$delta))&255;
  my $txt='';
  for (my $i=$p+1;$i<@by;$i++){ my $c=($t->[$by[$i]]-($i+$delta))&255; $o[$i-$p]=$c }
  my $s=pack('C*',@o);
  my $asc = () = $s =~ /[\x20-\x7e]{8,}/g;
  my $total=0; $total += length($1) while $s =~ /([\x20-\x7e]{8,})/g;
  my $hit = $s =~ /Xybwa/ ? 'XYBWA' : ($s =~ /spr_|obj_|rm_/ ? 'prefixes' : 'none');
  printf "delta=%d: %d ascii runs >=8, %d ascii chars, keyword: %s\n",$delta,$asc,$total,$hit;
  printf "  head: %s\n", join(' ', map { ord } split //, substr($s,0,12));
  my @runs = ($s =~ /([\x20-\x7e]{10,})/g);
  printf "  sample: %s\n", substr($runs[0],0,70) if @runs;
}
