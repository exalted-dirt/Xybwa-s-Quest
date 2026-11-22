use strict; use warnings;

my $file = shift or die "usage: $0 <gmk>\n";
open(my $fh, '<:raw', $file) or die $!;
my $raw = do { local $/; <$fh> }; close $fh;

sub swap_table {
  my $seed = shift;
  my $a = 6 + ($seed % 250); my $b = int($seed / 250);
  my @t = (0 .. 255);
  for my $i (1 .. 10000) { my $j = 1 + (($i * $a + $b) % 254); @t[$j, $j+1] = @t[$j+1, $j] }
  my @inv = (0) x 256; $inv[ $t[$_] ] = $_ for 1 .. 255;
  return \@inv;
}
my $bill = unpack('V', substr($raw, 8, 4));
my $fred = unpack('V', substr($raw, 12, 4));
my $p = 16 + $bill * 4;
my $seed = unpack('V', substr($raw, $p, 4));
my $t = swap_table($seed);
$p += 4 + $fred * 4;
my @by = unpack('C*', $raw);
my @out = @by[0 .. 7];
push @out, $by[$p];
for (my $i = $p + 1; $i < @by; $i++) { push @out, ($t->[ $by[$i] ] - $i) & 255 }
my $gm = pack('C*', @out);
(my $safe = $file) =~ s/\.gmk$//; $safe =~ s/[^A-Za-z0-9]+/_/g;

# locate first resource: name preceded by its length, resource by its length, then count, then section version
my ($verpos, $firstname);
while ($gm =~ /([A-Za-z][A-Za-z0-9_]{3,40})/g) {
  my ($start, $s) = ($-[0], $1);
  next if $start < 60;
  next unless unpack('V', substr($gm, $start - 4, 4)) == length $s;
  my $vp = $start - 16;
  next if $vp < 32;
  my $v = unpack('V', substr($gm, $vp, 4));
  next unless $v >= 400 && $v <= 900;
  my $c = unpack('V', substr($gm, $vp + 4, 4));
  next unless $c >= 0 && $c <= 3000;
  next unless unpack('V', substr($gm, $vp + 8, 4)) > length($s);
  ($verpos, $firstname) = ($vp, $s);
  last;
}
die "could not locate resource sections\n" unless defined $verpos;

my $gameid = unpack('V', substr($gm, 8, 4));
my $sver   = unpack('V', substr($gm, 28, 4));
printf "=== %s ===\n", $file;
printf "game id %d | settings ver %d | settings block %d bytes\n", $gameid, $sver, $verpos - 28;

our $pos = $verpos;
sub ri { my $v = unpack('V', substr($gm, $pos, 4)); $pos += 4; $v }
sub rb { my ($l) = @_; my $s = substr($gm, $pos, $l); $pos += $l; $s }

my @order = qw(Sounds Sprites Backgrounds Paths Scripts Fonts Timelines Objects Rooms);
my %sect;
for my $type (@order) {
  my $v = ri(); my $c = ri(); my @items;
  for (1 .. $c) { my $l = ri(); push @items, rb($l) }
  $sect{$type} = { v => $v, items => \@items };
}

sub name_at {
  my ($b, $off) = @_;
  return undef if length($b) < $off + 4;
  my $l = unpack('V', substr($b, $off, 4));
  return undef unless $l >= 1 && $l <= 80 && $off + 4 + $l <= length($b);
  my $s = substr($b, $off + 4, $l);
  return undef unless $s =~ /^[\x21-\x7e][\x20-\x7e]*$/;
  return ($s, $off + 4 + $l);
}

my $listing = '';
my $add = sub { $listing .= join('', @_) . "\n"; print $listing =~ /.*\n\z/s ? '' : ''; };
my @report;
push @report, sprintf("%-12s %s", 'TYPE', 'COUNT');
push @report, sprintf("%-12s %d", $_, scalar @{ $sect{$_}->{items} }) for @order;

mkdir '.gmkwork/scripts' unless -d '.gmkwork/scripts';
open(my $lf, '>', ".gmkwork/$safe-listing.txt") or die $!;
print $lf "=== $file ===\n";
print $lf "game id $gameid, settings ver $sver\n\n";
for my $type (@order) {
  my $s = $sect{$type};
  print $lf sprintf("\n[%s] %d  (resource ver %d)\n", $type, scalar @{ $s->{items} }, $s->{v});
  for my $b (@{ $s->{items} }) {
    my ($nm, $end);
    ($nm, $end) = name_at($b, 4) if $type eq 'Scripts';
    ($nm, $end) = name_at($b, 0) unless defined $nm;
    if (!defined $nm) { print $lf sprintf("   <?> %d bytes\n", length $b); next }
    if ($type eq 'Scripts') {
      my $code = '';
      for my $extra (0, 8) {
        my $co = $end + $extra;
        next if $co + 8 > length $b;
        my $cl = unpack('V', substr($b, $co + 4, 4));
        next unless $cl && $co + 8 + $cl <= length $b;
        my $cand = substr($b, $co + 8, $cl);
        next unless $cand =~ /^[\x09\x0a\x0d\x20-\x7e]*$/;
        $code = $cand; last;
      }
      $code =~ s/\r//g;
      print $lf sprintf("   %-30s %4d lines of GML\n", $nm, scalar(split /\n/, $code));
      if ($code =~ /\S/) { my $sp = ".gmkwork/scripts/$safe--$nm.gml"; if (open(my $sf, '>:raw', $sp)) { print $sf $code; close $sf } }
    } else {
      my $extra = '';
      if ($type eq 'Rooms' && $end + 8 <= length $b) {
        my ($w, $h) = unpack('V2', substr($b, $end, 8));
        $extra = sprintf("  %dx%d", $w, $h) if $w > 0 && $w < 20000 && $h > 0 && $h < 20000;
      }
      print $lf sprintf("   %-30s %6d bytes%s\n", $nm, length $b, $extra);
    }
  }
}
close $lf;
my $txt = do { open(my $r, '<', ".gmkwork/$safe-listing.txt"); local $/; <$r> };
print $txt;
