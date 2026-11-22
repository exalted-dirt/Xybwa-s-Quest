use strict; use warnings;
my $f = shift;
open(my $fh,'<:raw',$f) or die $!; my $d = do{local $/;<$fh>}; close $fh;
my $iv = sub { return -1 if $_[0] < 0 || $_[0]+4 > length $d; unpack('V', substr($d,$_[0],4)) };
print "printable runs >=4 in the first 3000 bytes:\n";
my $head = substr($d, 0, 3000);
while ($head =~ /([\x20-\x7e]{4,})/g) { printf "  @%-5d %s\n", $-[0], substr($1,0,60) }
print "\nfirst 4-aligned offset where a plausible section header starts (ver 530/542/600/620/701/702/800 + sane count + valid name-first resources):\n";
my %vers = map { $_ => 1 } (530,542,600,620,701,702,800);
OUTER: for (my $o = 32; $o < 300000; $o += 4) {
  my $v = $iv->($o); next unless $vers{$v};
  my $c = $iv->($o + 4); next unless $c >= 0 && $c <= 400;
  my $pos = $o + 8; my $ok = 1;
  for my $i (1 .. $c) {
    my $L = $iv->($pos);
    if ($L < 12 || $L > 3000000 || $pos + 4 + $L > length $d) { $ok = 0; last }
    my $nl = $iv->($pos + 4);
    if ($nl < 1 || $nl > 64) { $ok = 0; last }
    my $nm = substr($d, $pos + 8, $nl);
    if ($nm !~ /^[\x21-\x7e][\x20-\x7e]*$/ || $pos + 8 + $nl > $pos + 4 + $L) { $ok = 0; last }
    $pos += 4 + $L;
  }
  next unless $ok;
  my $nv = $iv->($pos);
  printf "  @%d  ver=%d count=%d ends @%d  next header ver=%d\n", $o, $v, $c, $pos, $nv;
  last OUTER;
}
