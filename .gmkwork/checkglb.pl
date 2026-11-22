use strict; use warnings; use JSON::PP;
my $f = shift or die "usage: checkglb.pl file.glb\n";
open(my $h,'<:raw',$f) or die "$f: $!"; my $d = do{local $/;<$h>}; close $h;
my ($magic,$ver,$len) = unpack('a4 V V',$d);
printf "magic=%s version=%d declared=%d actual=%d\n",$magic,$ver,$len,length($d);
my ($jl,$jt) = unpack('V a4', substr($d,12,8));
my $json = substr($d,20,$jl);
my $j = eval { JSON::PP->new->decode($json) };
if(!$j){ print "JSON PARSE FAILED: $@\nJSON head: ", substr($json,0,300), "\n"; exit 1 }
printf "json ok (%d bytes) nodes=%d meshes=%d skins=%d anims=%d materials=%d images=%d accessors=%d views=%d\n",
 $jl, scalar @{$j->{nodes}//[]}, scalar @{$j->{meshes}//[]}, scalar @{$j->{skins}//[]},
 scalar @{$j->{animations}//[]}, scalar @{$j->{materials}//[]}, scalar @{$j->{images}//[]},
 scalar @{$j->{accessors}//[]}, scalar @{$j->{bufferViews}//[]};
print "animations: ", join(', ', map { $_->{name}.'('.scalar(@{$_->{channels}}).' channels)' } @{$j->{animations}//[]}), "\n";
print "joints: ", scalar @{$j->{skins}[0]{joints}//[]}, "  primitives: ", scalar @{$j->{meshes}[0]{primitives}//[]}, "\n";
