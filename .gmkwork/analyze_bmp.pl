#!/usr/bin/perl
# analyze_bmp.pl - palette, effective pixel grid and shading statistics from a BMP.
# usage: perl analyze_bmp.pl <file.bmp>
use strict; use warnings;

my $path = shift or die "usage: analyze_bmp.pl <file.bmp>\n";
open(my $fh, '<:raw', $path) or die "cannot open $path: $!\n";
local $/; my $d = <$fh>; close $fh;

die "not a BMP\n" unless substr($d,0,2) eq 'BM';
my $off = unpack('V', substr($d,10,4));
my $w   = unpack('l<', substr($d,18,4));
my $h   = unpack('l<', substr($d,22,4));
my $bpp = unpack('v', substr($d,28,2));
my $comp= unpack('V', substr($d,30,4));
my $topdown = $h < 0;
$h = abs($h);
my $bytespp = $bpp/8;
die "unsupported: ${bpp}bpp comp=$comp\n" unless $bpp == 24 || $bpp == 32;
die "compressed BMP unsupported (comp=$comp)\n" if $comp != 0;

my $rowbytes = int(($w*$bpp + 31)/32)*4;

sub px {
  my ($x,$y) = @_;
  my $ry = $topdown ? $y : ($h-1-$y);
  my $o = $off + $ry*$rowbytes + $x*$bytespp;
  return substr($d, $o, 3);   # BGR
}
sub rgb {
  my $bgr = shift;
  my ($b,$g,$r) = unpack('C3', $bgr);
  return ($r,$g,$b);
}

printf "FILE          %s\n", $path;
printf "SIZE          %dx%d, %dbpp, %d bytes\n", $w, $h, $bpp, length($d);

# ---- palette ----
my %hist;
my $total = 0;
for my $y (0..$h-1) {
  my $base = $off + ($topdown ? $y : ($h-1-$y)) * $rowbytes;
  for my $x (0..$w-1) {
    $hist{ substr($d, $base + $x*$bytespp, 3) }++;
    $total++;
  }
}
my $uniq = scalar keys %hist;
printf "\nPALETTE\n  unique colours: %d (%.3f%% of %d pixels)\n", $uniq, 100*$uniq/$total, $total;

my @sorted = sort { $hist{$b} <=> $hist{$a} } keys %hist;
my $cum = 0; my $ninety = 0;
for my $k (@sorted) { $cum += $hist{$k}; $ninety++; last if $cum >= $total*0.90; }
printf "  colours covering 90%% of pixels: %d\n", $ninety;
printf "  top 16:\n";
for my $k (@sorted[0..15]) {
  next unless defined $k;
  my ($r,$g,$b) = rgb($k);
  printf "    #%02x%02x%02x  %6.2f%%  (%d px)\n", $r,$g,$b, 100*$hist{$k}/$total, $hist{$k};
}

# ---- effective pixel grid ----
# For a block size n, a real n-px grid means every pixel equals the top-left pixel of its block.
print "\nPIXEL GRID (block uniformity, sampled)\n";
my $samples = 40000;
srand(12345);
my @pts;
for (1..$samples) { push @pts, [int(rand($w)), int(rand($h))] }
for my $n (1..12) {
  my $same = 0;
  for my $p (@pts) {
    my ($x,$y) = @$p;
    my $bx = $x - ($x % $n);
    my $by = $y - ($y % $n);
    $same++ if px($x,$y) eq px($bx,$by);
  }
  printf "  n=%-2d  uniform %6.2f%%\n", $n, 100*$same/scalar(@pts);
}

# ---- where do colour changes fall? ----
print "\nCHANGE ALIGNMENT (share of horizontal colour changes at column x %% n == 0)\n";
my %modvote; my $changes = 0;
for my $i (1..20000) {
  my $x = 1 + int(rand($w-2));
  my $y = int(rand($h));
  if (px($x,$y) ne px($x-1,$y)) { $changes++; $modvote{$x % 12}++; }
}
for my $n (2,3,4,5,6,8) {
  my $aligned = 0;
  for my $m (0..11) { $aligned += $modvote{$m} // 0 if $m % $n == 0; }
  printf "  n=%-2d  %5.1f%% aligned (%d changes sampled)\n", $n, 100*$aligned/($changes||1), $changes;
}

# ---- luminance structure ----
print "\nLUMINANCE (16 bins, 0=black .. 15=white)\n";
my @lum = (0) x 16;
for my $y (0..$h-1) {
  my $base = $off + ($topdown ? $y : ($h-1-$y)) * $rowbytes;
  for my $x (0..$w-1) {
    my ($r,$g,$b) = rgb(substr($d, $base + $x*$bytespp, 3));
    my $l = int((0.299*$r + 0.587*$g + 0.114*$b) / 16);
    $l = 15 if $l > 15;
    $lum[$l]++;
  }
}
for my $i (0..15) {
  printf "  %2d: %5.2f%% %s\n", $i, 100*$lum[$i]/$total, '#' x int(60*$lum[$i]/$total*4);
}
