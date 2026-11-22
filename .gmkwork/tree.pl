use strict; use warnings;
my $file=shift or die; open(my $fh,'<:raw',$file) or die $!; my $raw=do{local $/;<$fh>}; close $fh;
sub swap_table { my $seed=shift; my $a=6+($seed%250); my $b=int($seed/250);
  my @t=(0..255); for my $i (1..10000){ my $j=1+(($i*$a+$b)%254); @t[$j,$j+1]=@t[$j+1,$j] }
  my @inv=(0)x256; $inv[$t[$_]]=$_ for 1..255; return \@inv }
my $bill=unpack('V',substr($raw,8,4)); my $fred=unpack('V',substr($raw,12,4));
my $p=16+$bill*4; my $seed=unpack('V',substr($raw,$p,4)); my $t=swap_table($seed);
$p += 4+$fred*4;
my @by=unpack('C*',$raw); my @o=@by[0..7]; push @o,$by[$p];
for (my $i=$p+1;$i<@by;$i++){ push @o,($t->[$by[$i]]-$i)&255 }
my $d=pack('C*',@o); my $len=length $d;
(my $safe=$file) =~ s/\.gmk$//; $safe =~ s/[^A-Za-z0-9]+/_/g;
my $i32 = sub { return -1 if $_[0]<0 || $_[0]+4>$len; unpack('V',substr($d,$_[0],4)) };

# find the resource tree: a node named "Sprites" with status 1
my $start = -1;
my $at = index($d, 'Sprites', 0);
while ($at >= 0) {
  my $base = $at - 16;
  my ($st,$grp,$idx,$nl) = map { $i32->($base + 4*$_) } 0..3;
  if ($st == 1 && $grp >= 1 && $grp <= 13 && $idx >= 0 && $nl == 7) { $start = $base; last }
  $at = index($d, 'Sprites', $at + 1);
}
die "tree not found\n" if $start < 0;

our $pos;
sub node {
  my $st  = $i32->($pos); my $grp = $i32->($pos+4);
  my $idx = $i32->($pos+8); my $nl = $i32->($pos+12);
  die "bad node at $pos\n" if $nl < 1 || $nl > 80 || $st < 1 || $st > 3;
  my $name = substr($d, $pos+16, $nl);
  my $cont = $i32->($pos+16+$nl);
  $pos += 20 + $nl;
  die "implausible contents\n" if $cont < 0 || $cont > 500;
  my @kids;
  push @kids, node() for 1 .. $cont;
  return { status=>$st, group=>$grp, index=>$idx, name=>$name, kids=>\@kids };
}
$pos = $start;
my @roots;
for (1 .. 12) {
  last if $pos + 20 > $len;
  my $st = $i32->($pos);
  last unless $st >= 1 && $st <= 3;
  push @roots, node();
}
die "no roots\n" unless @roots;
my $end = $pos;

my @out;
push @out, "=== $file ===";
push @out, sprintf("resource tree at %d, %d root nodes, ends %d of %d", $start, scalar @roots, $end, $len);
my $walk; $walk = sub {
  my ($n, $depth) = @_;
  push @out, sprintf("%s%s%s", '  ' x $depth, $n->{name},
    $n->{status} == 2 ? sprintf("  [group, %d]", scalar @{ $n->{kids} }) : '');
  $walk->($_, $depth+1) for @{ $n->{kids} };
};
$walk->($_, 1) for @roots;
open(my $lf,'>',".gmkwork/$safe-tree.txt") or die $!;
print $lf join("\n",@out),"\n"; close $lf;
print join("\n",@out),"\n";
printf "\n-> .gmkwork/%s-tree.txt\n", $safe;
