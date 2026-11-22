use strict; use warnings;
my $f = shift;
open(my $fh,'<:raw',$f) or die $!; my $d = do{local $/;<$fh>}; close $fh;
printf "len %d\n", length $d;
printf "first 48 bytes hex: %s\n", unpack('H*', substr($d,0,48));
printf "first 48 as text : %s\n", (join '', map { ($_>=32&&$_<127)?chr($_):'.' } unpack('C*',substr($d,0,48)));
my %h; $h{ chr($_) }++ for unpack('C*',$d);
my @top = sort { $h{$b} <=> $h{$a} } keys %h;
printf "top bytes: %s\n", join ' ', map { sprintf('%02X:%d',ord,$h{$_}) } @top[0..11];
my $n = () = $d =~ /Xybwa/g;
printf "\n'Xybwa' occurrences: %d\n", $n;
my $pos = 0;
my $c = 0;
while ($d =~ /Xybwa/g) {
  last if $c++ >= 3;
  my $s = $-[0] - 100; $s = 0 if $s < 0;
  my $frag = substr($d, $s, 240);
  $frag =~ s/[^\x20-\x7e]//g;
  printf "  @%d: %s\n", $-[0], substr($frag,0,220);
}
print "\nfirst 14 ascii runs >=8, with offsets:\n";
my $k = 0;
while ($d =~ /([\x20-\x7e]{8,})/g) {
  printf "  @%-8d %s\n", $-[0], substr($1,0,60);
  last if ++$k >= 14;
}
