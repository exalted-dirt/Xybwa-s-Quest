use strict; use warnings;

my $file = shift or die "usage: $0 <gmk>\n";
open(my $fh, '<:raw', $file) or die $!;
my $raw = do { local $/; <$fh> }; close $fh;

sub swap_table {
  my $seed = shift;
  my $a = 6 + ($seed % 250);
  my $b = int($seed / 250);
  my @t0 = (0 .. 255);
  for my $i (1 .. 10000) {
    my $j = 1 + (($i * $a + $b) % 254);
    my $t = $t0[$j]; $t0[$j] = $t0[$j + 1]; $t0[$j + 1] = $t;
  }
  my @t1 = (0) x 256;
  $t1[ $t0[$_] ] = $_ for 1 .. 255;
  return \@t1;
}

my $bill = unpack('V', substr($raw, 8, 4));
my $fred = unpack('V', substr($raw, 12, 4));
my $p    = 16 + $bill * 4;
my $seed = unpack('V', substr($raw, $p, 4));
my $t1   = swap_table($seed);
$p += 4 + $fred * 4;

my @bytes = unpack('C*', $raw);
my @out   = @bytes[0 .. 7];
push @out, $bytes[$p];
for (my $off = $p + 1; $off < @bytes; $off++) {
  push @out, ($t1->[ $bytes[$off] ] - $off) & 255;
}
my $gm = pack('C*', @out);

(my $safe = $file) =~ s/\.gmk$//; $safe =~ s/[^A-Za-z0-9]+/_/g;
open(my $o, '>:raw', ".gmkwork/$safe.deobfuscated") or die $!;
print $o $gm; close $o;

printf "=== %s ===\n", $file;
printf "GMKrypt: Bill=%d Fred=%d seed=%d -> %d bytes\n", $bill, $fred, $seed, length $gm;

our ($gmref, $pos);
$gmref = \$gm; $pos = 8;
sub ri { my $v = unpack('V', substr(${ $gmref }, $pos, 4)); $pos += 4; $v }
sub rbytes { my ($l) = @_; my $s = substr(${ $gmref }, $pos, $l); $pos += $l; $s }

my $gameid  = ri();
my $guid    = rbytes(16);
my $sver    = ri();
my $slen    = ri();
my $setblob = rbytes($slen);
printf "game id %d, settings ver %d (%d bytes)\n", $gameid, $sver, $slen;

my @order = qw(Sounds Sprites Backgrounds Paths Scripts Fonts Timelines Objects Rooms);
my %sect;
for my $type (@order) {
  my $ver = ri();
  my $cnt = ri();
  my @items;
  for (1 .. $cnt) { my $len = ri(); push @items, rbytes($len) }
  $sect{$type} = { ver => $ver, items => \@items };
}

sub name_at {
  my ($b, $off) = @_;
  return undef if length($b) < $off + 4;
  my $l = unpack('V', substr($b, $off, 4));
  return undef unless $l >= 1 && $l <= 64 && $off + 4 + $l <= length($b);
  my $s = substr($b, $off + 4, $l);
  return undef unless $s =~ /^[\x21-\x7e][\x20-\x7e]*$/;
  return ($s, $off + 4 + $l);
}

for my $type (@order) {
  my $s = $sect{$type};
  printf "\n-- %s: %d (res ver %d)\n", $type, scalar @{ $s->{items} }, $s->{ver};
  for my $b (@{ $s->{items} }) {
    my ($nm, $end);
    ($nm, $end) = name_at($b, 4) if $type eq 'Scripts';
    ($nm, $end) = name_at($b, 0) unless defined $nm;
    if (!defined $nm) { printf "   <?> %d bytes\n", length $b; next }
    if ($type eq 'Scripts') {
      my $co   = $end + 8 + 4;
      my $clen = unpack('V', substr($b, $co, 4));
      my $code = ($clen && $co + 4 + $clen <= length $b) ? substr($b, $co + 4, $clen) : '';
      $code =~ s/\r//g;
      printf "   %-26s %3d lines\n", $nm, scalar(split /\n/, $code);
      if ($code =~ /\S/) {
        my $path = ".gmkwork/scripts/$safe-$nm.gml";
        if (open(my $sf, '>:raw', $path)) { print $sf $code; close $sf }
      }
    } else {
      printf "   %-26s %5d bytes\n", $nm, length $b;
    }
  }
}
