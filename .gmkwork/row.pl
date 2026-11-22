use strict; use warnings;
my $f = 'CANON.md';
open(my $fh, '<:raw', $f) or die $!; my @l = <$fh>; close $fh;
my $row = "| 2026-11-07 | ***Jodyeil* identified, and it is not a place.** **[C] Yours:** the spelling is an alternate of the older **Jadaol**, and the cave it names is **Songmaiden Hollow**. So the `Jodyeil_Cave_Settings` script in `Xybwa's_Quest.gmk` is the Hollow's settings, not a second cave — and *Jadaol* is the withdrawn *ja + daol* reading of **Hadol** keeping the *J* Vrak does not have, which makes all three spellings one town: **Jodyeil** in the game files, **Jadaol** in the older notes, **Hadol** in script and speech. **[I]** That closes the drift honestly — a *J* is a pre-alphabet letter and *-ao-*/*-yei-* are spellings of sounds a consonant script writes without vowel letters — so the variants are three hands on one name, not three places. **[?]** Why the project drifted to a form further from Hadol than Jadaol is not explained, and does not need to be; nobody in Abraknyr would read either as the town. Noted in [03-places.md](canon/03-places.md) under Hadol and the Hollow, and in [01-vrak-language.md](canon/01-vrak-language.md) §Hadol. |\n";
my $n = 0;
for my $i (0 .. $#l) {
  next unless $l[$i] =~ /meet a \*Yamit\* twice/;
  $l[$i] .= $row; $n = $i + 1; last;
}
die "anchor not found\n" unless $n;
open(my $o, '>:raw', $f) or die $!; print $o @l; close $o;
printf "inserted after line %d\n", $n;
