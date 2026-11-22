use strict; use warnings;
my ($f, @names) = @ARGV;
open(my $fh, '<:raw', $f) or die $!; my $d = do { local $/; <$fh> }; close $fh;
for my $n (@names) {
  my $p = 0; my $hits = 0;
  while (($p = index($d, $n, $p)) >= 0 && $hits < 3) {
    $p += length($n); $hits++;
    my $tail = substr($d, $p, 48);
    my @i = unpack('l<12', $tail);
    printf "%-24s @%-7d ints: %s\n", $n, $p, join(' ', @i);
  }
  print "  -- $n not found\n" unless $hits;
}
