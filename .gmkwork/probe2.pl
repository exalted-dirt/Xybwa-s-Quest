use strict; use warnings;
my $f=shift; open(my $fh,'<:raw',$f) or die $!; my $d=do{local $/;<$fh>}; close $fh;
for my $key ('XybwaTitleTheme_WAV','CharacterSpr6x6','QuestSPR','BoundarySpr16x16') {
  my $o = index($d,$key);
  printf "%-22s at %s\n", $key, ($o>=0?$o:'not found');
}
my $o = index($d,'XybwaTitleTheme_WAV');
print "\nints around the first sound name ($o):\n";
for my $k (-7 .. 6) {
  my $pos = $o + 4*$k;
  next if $pos < 0;
  printf "  name%+d  @%-8d = %s\n", $k, $pos, unpack('V',substr($d,$pos,4));
}
print "\nhex of the 48 bytes before the name:\n";
print "  ", unpack('H*', substr($d, $o-48, 48)), "\n";
print "text:  ";
my $t = substr($d, $o-48, 60); $t =~ s/[^\x20-\x7e]/./g; print "$t\n";
print "\nall offsets of 'WAV' and 'SPR' suffixes (first 12 each):\n";
my $n=0; while ($d =~ /WAV/g) { printf "  WAV @%d  ctx='%s'\n", $-[0], do { my $c=substr($d,$-[0]-24,24); $c=~s/[^\x20-\x7e]/./g; $c }; last if ++$n>=6 }
$n=0; while ($d =~ /SPR/g) { printf "  SPR @%d  ctx='%s'\n", $-[0], do { my $c=substr($d,$-[0]-22,22); $c=~s/[^\x20-\x7e]/./g; $c }; last if ++$n>=6 }
