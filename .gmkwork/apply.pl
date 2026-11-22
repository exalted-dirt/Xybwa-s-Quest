use strict; use warnings;

my @jobs = (
[ 'canon/03-places.md',
  "in [01-vrak-language.md](01-vrak-language.md).\n\nThat is not decoration.",
  "in [01-vrak-language.md](01-vrak-language.md).\n\n".
  "**The older spelling is *Jadaol* [C].** Older material writes the town that way, and the game\n".
  "project has it worn further still to **Jodyeil**. Both keep a *J* and a vowel cluster Vrak has\n".
  "no letters for, which is what makes them read as pre-alphabet spellings rather than Vrak ones:\n".
  "the *ja + daol* reading was withdrawn when the name was coined, but the spelling outlived the\n".
  "argument. Three hands, one town — *Jodyeil* in the game files, *Jadaol* in the older notes,\n".
  "**Hadol** on the page and in the street. **[?]** Which of them a speaker of Vrak would even\n".
  "recognise as the name is a question the alphabet settles: only Hadol.\n\n".
  "That is not decoration."
],
[ 'canon/03-places.md',
  "parents are the two below, and those are real.\n",
  "parents are the two below, and those are real.\n".
  "- **In the project [C].** The `Jodyeil_Cave_Settings` script in `Xybwa's_Quest.gmk` is this\n".
  "  cave, not another one. *Jodyeil* is a later spelling of the old **Jadaol**, which is Hadol, so\n".
  "  the file names the town's cave and nothing else — the Hollow keeps no name of its own beyond\n".
  "  the one the town gives it.\n"
],
[ 'canon/01-vrak-language.md',
  "Since both forms end in the same word, the relationship is legible on the page.\n",
  "Since both forms end in the same word, the relationship is legible on the page.\n\n".
  "**[C] The old spelling.** Older material writes the town **Jadaol**, and the game project has\n".
  "drifted further to **Jodyeil**. Neither is Vrak: both keep a *J*, which the alphabet does not\n".
  "have, and vowel clusters (*-ao-*, *-yei-*) that a consonant script never writes. That is the\n".
  "useful part — the variants are an earlier and a later hand on one name rather than three words,\n".
  "and **Hadol** is the only form a Vrak scribe actually sets down.\n"
],
[ 'CANON.md',
  "said \"ha-DOHL,\" written h-a-d-l (h-d-l worn). |",
  "said \"ha-DOHL,\" written h-a-d-l (h-d-l worn). Older spellings **Jadaol**, **Jodyeil** — same town. |"
],
[ 'CANON.md',
  "and [01-vrak-language.md](canon/01-vrak-language.md) §10. |\n",
  "and [01-vrak-language.md](canon/01-vrak-language.md) §10. |\n".
  "| 2026-11-07 | ***Jodyeil* identified, and it is not a place.** **[C] Yours:** the spelling is an alternate of the older **Jadaol**, and the cave it names is **Songmaiden Hollow**. So the `Jodyeil_Cave_Settings` script in `Xybwa's_Quest.gmk` is the Hollow's settings, not a second cave — and *Jadaol* is the withdrawn *ja + daol* reading of **Hadol** keeping the *J* Vrak does not have, which makes all three spellings one town: **Jodyeil** in the game files, **Jadaol** in the older notes, **Hadol** in script and speech. **[I]** That closes the drift honestly — a *J* is a pre-alphabet letter and *-ao-*/*-yei-* are spellings of sounds a consonant script writes without vowel letters — so the variants are three hands on one name, not three places. **[?]** Why the project drifted to a form further from Hadol than Jadaol is not explained, and does not need to be; nobody in Abraknyr would read either as the town. Noted in [03-places.md](canon/03-places.md) under Hadol and the Hollow, and in [01-vrak-language.md](canon/01-vrak-language.md) §Hadol. |\n"
],
);

for my $j (@jobs) {
  my ($f, $old, $new) = @$j;
  open(my $fh, '<:raw', $f) or die "$f: $!";
  my $d = do { local $/; <$fh> }; close $fh;
  my $n = () = $d =~ /\Q$old\E/g;
  if ($n != 1) { printf "SKIP  %-28s match=%d  (%.40s)\n", $f, $n, $old; next }
  $d =~ s/\Q$old\E/$new/;
  open(my $out, '>:raw', $f) or die $!; print $out $d; close $out;
  printf "OK    %-28s +%d chars\n", $f, length($new) - length($old);
}
