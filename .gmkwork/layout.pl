use strict; use warnings;
my $f = shift;
open(my $fh,'<:raw',$f) or die $!; my $d = do{local $/;<$fh>}; close $fh;
my $iv = sub { my $o = shift; return '--' if $o < 0 || $o+4 > length $d; unpack('V', substr($d,$o,4)) };
print "ints at stream offset 0..108 (every 4 bytes):\n";
for (my $o = 0; $o <= 108; $o += 4) { printf "  @%3d = %-12d hex %s\n", $o, $iv->($o), unpack('H*', substr($d,$o,4)) }
print "\nname candidates in the first 40 KB (name preceded by its own length):\n";
my $region = substr($d, 0, 40000);
while ($region =~ /([A-Za-z][A-Za-z0-9_]{3,39})/g) {
  my ($st, $nm) = ($-[0], $1);
  next unless $iv->($st - 4) == length $nm;
  printf "  name @%-6d %-26s | before: %s | after name end (+%d): %s\n",
    $st, $nm,
    join(',', map { $iv->($st - 4 - 4*$_) } reverse 1..3),
    length($nm),
    join(',', map { $iv->($st + length($nm) + 4*$_) } 0..4);
}
