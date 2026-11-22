use strict; use warnings;
my $f=shift; open(my $fh,'<:raw',$f) or die $!; my $d=do{local $/;<$fh>}; close $fh;
my $len=length $d;
my $i32 = sub { return -1 if $_[0]<0 || $_[0]+4>$len; unpack('V',substr($d,$_[0],4)) };

my @rec;
for (my $p = 0; $p + 8 < $len; $p++) {
  my $e = $i32->($p);
  next unless $e == 0 || $e == 1;
  my $L = $i32->($p + 4);
  next unless $L >= 3 && $L <= 48;
  my $s = substr($d, $p + 8, $L);
  next unless $s =~ /^[A-Za-z_][A-Za-z0-9_ .()\[\]-]*$/;
  my $nxt = substr($d, $p + 8 + $L, 1);
  next if $nxt =~ /[A-Za-z0-9_]/;
  push @rec, [$p, $e, $s];
}
printf "name records: %d\n", scalar @rec;
my $prev = -1000;
for my $r (@rec[0 .. ($#rec > 55 ? 55 : $#rec)]) {
  printf "  %-6s @%-8d exists=%d  %s\n", ($r->[0]-$prev > 400 ? "GAP" : ""), $r->[0], $r->[1], $r->[2];
  $prev = $r->[0];
}
print "\n... last 8:\n";
for my $r (@rec[$#rec-7 .. $#rec]) { printf "  @%-8d exists=%d  %s\n", $r->[0], $r->[1], $r->[2] }

my %vers = map { $_ => 1 } (400,430,440,500,520,530,540,541,542,543,600,620,700,701,702,710,800);
print "\ncandidate section headers (version, count) with a name record within 12 bytes:\n";
my %recat = map { $_->[0] => 1 } @rec;
my $n = 0;
for (my $h = 0; $h + 12 < $len; $h++) {
  my $v = $i32->($h); next unless $vers{$v};
  my $c = $i32->($h + 4); next unless $c >= 0 && $c <= 400;
  my $near = grep { $recat{$_} } ($h + 8, $h + 9, $h + 10, $h + 11, $h + 12);
  next unless $near;
  printf "  @%-8d ver=%-3d count=%-3d  next name: %s\n", $h, $v, $c,
    do { my ($r) = grep { $_->[0] >= $h && $_->[0] <= $h + 12 } @rec; $r ? $r->[2] : '-' };
  last if ++$n >= 22;
}
