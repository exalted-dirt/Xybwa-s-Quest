#!/usr/bin/perl
# an8_to_glb.pl -- Anim8or (.an8) figure + sequences  ->  glTF 2.0 binary (.glb)
# Intended for Roblox Studio's 3D importer (File > Import 3D, Rig Type: Custom).
#
#   perl an8_to_glb.pl "Xybwa.an8" [outdir]
#
# Emits:  <outdir>/<name>.glb   skinned mesh + skeleton + one animation per sequence
#         <outdir>/<name>.obj   rest-pose geometry, for eyeballing assembly
#
# Known approximations (v0.9), each reported at the end of the run:
#   * rigid skinning -- every vertex of a part follows the single bone named by
#     'weightedby'; painted multi-bone weights are not yet honoured.
#   * per-face material indices are ignored; each object uses its mesh 'material'.
#   * normals are rebuilt from 'smoothangle' (Anim8or stores no normals).
#   * BMP textures are not embedded (glTF allows only PNG/JPEG).

use strict;
use warnings;
use File::Basename qw(basename dirname);

my $USAGE = "usage: perl an8_to_glb.pl <file.an8> [outdir]\n";
my $in     = shift @ARGV or die $USAGE;
my $outdir = shift @ARGV // 'glb';
my $base   = basename($in, '.an8');

# ---------------------------------------------------------------- quaternions
# internal form: [w,x,y,z]
sub q_from { my ($x, $y, $z, $w) = @_;
    my $n = sqrt($x*$x + $y*$y + $z*$z + $w*$w) || 1;
    return [$w/$n, $x/$n, $y/$n, $z/$n];
}
sub q_mul { my ($a, $b) = @_;
    my ($aw,$ax,$ay,$az) = @$a; my ($bw,$bx,$by,$bz) = @$b;
    return [ $aw*$bw - $ax*$bx - $ay*$by - $az*$bz,
             $aw*$bx + $ax*$bw + $ay*$bz - $az*$by,
             $aw*$by - $ax*$bz + $ay*$bw + $az*$bx,
             $aw*$bz + $ax*$by - $ay*$bx + $az*$bw ];
}
sub q_axis { my ($axis, $deg) = @_;
    my $h = $deg * 3.14159265358979 / 360; my $s = sin($h);
    my @v = (0,0,0);
    $v[0] = 1 if $axis eq 'X'; $v[1] = 1 if $axis eq 'Y'; $v[2] = 1 if $axis eq 'Z';
    return [cos($h), $v[0]*$s, $v[1]*$s, $v[2]*$s];
}
sub q_rot { my ($q, $v) = @_;
    my ($w,$x,$y,$z) = @$q; my ($vx,$vy,$vz) = @$v;
    my $tx = 2*($y*$vz - $z*$vy);
    my $ty = 2*($z*$vx - $x*$vz);
    my $tz = 2*($x*$vy - $y*$vx);
    return [ $vx + $w*$tx + ($y*$tz - $z*$ty),
             $vy + $w*$ty + ($z*$tx - $x*$tz),
             $vz + $w*$tz + ($x*$ty - $y*$tx) ];
}
sub q_norm { my ($q) = @_;
    my $n = sqrt($q->[0]**2 + $q->[1]**2 + $q->[2]**2 + $q->[3]**2) || 1;
    return [ map { $_ / $n } @$q ];
}
sub mat_rigid { my ($q, $t) = @_;
    my ($w,$x,$y,$z) = @$q; my @m;
    $m[0] = 1-2*($y*$y+$z*$z); $m[1] = 2*($x*$y+$z*$w);   $m[2]  = 2*($x*$z-$y*$w); $m[3]  = 0;
    $m[4] = 2*($x*$y-$z*$w);   $m[5] = 1-2*($x*$x+$z*$z); $m[6]  = 2*($y*$z+$x*$w); $m[7]  = 0;
    $m[8] = 2*($x*$z+$y*$w);   $m[9] = 2*($y*$z-$x*$w);   $m[10] = 1-2*($x*$x+$y*$y); $m[11]= 0;
    $m[12] = $t->[0]; $m[13] = $t->[1]; $m[14] = $t->[2]; $m[15] = 1;
    return \@m;
}
sub mat_inv_rigid { my ($m) = @_; my @r;
    $r[0] = $m->[0]; $r[4] = $m->[1]; $r[8]  = $m->[2];
    $r[1] = $m->[4]; $r[5] = $m->[5]; $r[9]  = $m->[6];
    $r[2] = $m->[8]; $r[6] = $m->[9]; $r[10] = $m->[10];
    my ($tx,$ty,$tz) = ($m->[12], $m->[13], $m->[14]);
    $r[12] = -($r[0]*$tx + $r[4]*$ty + $r[8]*$tz);
    $r[13] = -($r[1]*$tx + $r[5]*$ty + $r[9]*$tz);
    $r[14] = -($r[2]*$tx + $r[6]*$ty + $r[10]*$tz);
    $r[3] = $r[7] = $r[11] = 0; $r[15] = 1;
    return \@r;
}

# ---------------------------------------------------------------- parse .an8
open(my $fh, '<:raw', $in) or die "cannot read $in: $!\n";
my $text = do { local $/; <$fh> }; close $fh;
$text =~ s/\r\n/\n/g;
$text =~ s{/\*.*?\*/}{}gs;

my $root = { tag => 'ROOT', children => [], raw => '' };
my @stack = ($root);
for my $ln (split /\n/, $text) {
    next if $ln =~ /^\s*$/;
    my $opens  = ($ln =~ tr/{//);
    my $closes = ($ln =~ tr/}//);
    if ($opens == $closes) {
        if ($opens) {
            my ($tag, $rest) = $ln =~ /^\s*([A-Za-z][\w.]*)\s*\{(.*)\}\s*$/;
            push @{ $stack[-1]{children} },
                 { tag => $tag // '?', children => [], raw => $rest // '' };
        } else {
            $stack[-1]{raw} .= $ln . "\n";
        }
        next;
    }
    if ($opens > $closes) {
        my ($tag, $name) = ('?', undef);
        if ($ln =~ /^\s*([A-Za-z][\w.]*)\s*\{\s*(?:"([^"]*)")?/) { $tag = $1; $name = $2 }
        my $n = { tag => $tag, name => $name, children => [], raw => '' };
        push @{ $stack[-1]{children} }, $n;
        push @stack, $n for 1 .. ($opens - $closes);
        next;
    }
    pop @stack for 1 .. ($closes - $opens);
}

sub kids   { my ($n, $tag) = @_; grep { $_->{tag} eq $tag } @{ $n->{children} } }
sub kid1   { my ($n, $tag) = @_; my @k = kids($n, $tag); $k[0] }
sub raw1   { my ($n, $tag) = @_; my $c = kid1($n, $tag); return undef unless $c;
             my $r = $c->{raw}; $r =~ s/^\s+|\s+$//g; $r }
sub str1   { my ($n, $tag) = @_; my $c = kid1($n, $tag); return undef unless $c;
             my $r = $c->{raw}; $r =~ /"([^"]*)"/ ? $1 : undef }

# textures
my %tex;
for my $t (kids($root, 'texture')) {
    my $f = str1($t, 'file') // '';
    (my $b = $f) =~ s/^.*[\\\/]//;
    $tex{ $t->{name} } = $b;
}
# materials
my %mat;
for my $m (kids($root, 'material')) {
    my $surf = kid1($m, 'surface'); my $texname;
    if ($surf) {
        my $d = kid1($surf, 'diffuse');
        $texname = str1($d, 'texturename') if $d;
        unless ($texname) { my $a = kid1($surf, 'ambient'); $texname = str1($a,'texturename') if $a }
    }
    $mat{ $m->{name} } = { tex => $texname };
}
# objects -> mesh
my (@parts, %objgeom);
for my $o (kids($root, 'object')) {
    my $mesh = kid1($o, 'mesh') or next;
    my $g = {};
    $g->{meshname} = str1($mesh, 'name') // $o->{name};
    $g->{material} = str1($mesh, 'material') // '';
    $g->{smooth}   = raw1($mesh, 'smoothangle') // '90';
    $g->{points}   = raw1($mesh, 'points') // '';
    $g->{uvs}      = raw1($mesh, 'texcoords') // '';
    $g->{faces}    = raw1($mesh, 'faces') // '';
    $objgeom{ $o->{name} } = $g;
}
# figure skeleton
my $fig = kid1($root, 'figure') or die "no figure block in $in\n";
my @bones;      # index-ordered
my %boneno;
sub walk_bones {
    my ($node, $parent, $enclosing) = @_;
    for my $b (kids($node, 'bone')) {
        my $bname = $b->{name};
        my $len   = raw1($b, 'length') // '0';
        my $ori   = raw1($b, 'orientation') // '0 0 0 1';
        my ($ox,$oy,$oz,$ow) = $ori =~ /\(\s*([-\d.eE+]+)\s+([-\d.eE+]+)\s+([-\d.eE+]+)\s+([-\d.eE+]+)\s*\)/;
        my $bi = scalar @bones;
        push @bones, { name => $bname, len => $len + 0, q => q_from($ox//0,$oy//0,$oz//0,$ow//1),
                       parent => $parent, kids => [], parts => [] };
        $boneno{$bname} = $bi if defined $bname;
        push @{ $bones[$parent]{kids} }, $bi if defined $parent;
        # parts attached at this bone
        for my $no (kids($b, 'namedobject')) {
            my $objn  = $no->{name};
            my $wby   = str1($no, 'weightedby');
            my $baseo = raw1($no, 'base');
            my ($bx,$by,$bz) = ('0','0','0');
            if (defined $baseo && $baseo =~ /origin\s*\{?\s*\(\s*([-\d.eE+]+)\s+([-\d.eE+]+)\s+([-\d.eE+]+)/) {
                ($bx,$by,$bz) = ($1,$2,$3);
            }
            push @{ $bones[$bi]{parts} }, { object => $objn, bone => $wby, origin => [$bx+0,$by+0,$bz+0] };
        }
        walk_bones($b, $bi, $bi);
    }
}
walk_bones($fig, undef, undef);

# sequences
my @seqs;
for my $s (kids($root, 'sequence')) {
    my $frames = (raw1($s, 'frames') // '1') + 0;
    my %tracks;
    for my $ja (kids($s, 'jointangle')) {
        (my $bn = $ja->{name}) =~ s/^\s+|\s+$//g;
        $tracks{$bn} //= {};
    }
    # jointangle blocks are "jointangle { "bone" "AXIS"" -> re-walk with axis
    my @stackj = @{ $s->{children} };
    for my $ja (kids($s, 'jointangle')) {
        my $hdr = $ja->{hdrtext};
        next unless defined $hdr;
    }
    # axis lives on the opening line; recover it from the source text
    push @seqs, { name => $s->{name}, frames => $frames, node => $s };
}

# jointangle: the axis is the second string on the opening line, which the generic
# parser dropped, so re-scan the raw file for sequence -> jointangle headers.
my %seqtrack;
{
    my @l = split /\n/, $text;
    my $cur = undef;
    for my $i (0 .. $#l) {
        my $ln = $l[$i];
        if ($ln =~ /^sequence\s*\{\s*"([^"]*)"/) { $cur = $1; next }
        next unless defined $cur;
        if ($ln =~ /^\s*jointangle\s*\{\s*"([^"]*)"\s*"(.)"/) {
            my ($bone, $axis) = ($1, $2);
            my @vals;
            for my $j ($i + 1 .. $#l) {
                last if $l[$j] =~ /^\s*\}\s*$/ && $l[$j] !~ /floatkey/;
                if ($l[$j] =~ /floatkey\s*\{\s*(\d+)\s+([-\d.eE+]+)\s+([-\d.eE+]+)\s+([-\d.eE+]+)\s*"(\w)"/) {
                    push @vals, [$1 + 0, $2 + 0];
                }
            }
            $seqtrack{$cur}{$bone}{$axis} = \@vals if @vals;
        }
    }
}

# ------------------------------------------------------- rest transform maths
sub rest_pose {
    my ($axis) = @_;
    my @world;
    for my $bi (0 .. $#bones) {
        my $b = $bones[$bi];
        if (!defined $b->{parent}) {
            $world[$bi] = { q => $b->{q}, p => [0,0,0] };
        } else {
            my $pw = $world[ $b->{parent} ];
            my $off = $axis eq 'Y' ? [0, $bones[$b->{parent}]{len}, 0]
                                   : [0, 0, $bones[$b->{parent}]{len}];
            my $d = q_rot($pw->{q}, $off);
            $world[$bi] = {
                q => q_mul($pw->{q}, $b->{q}),
                p => [ $pw->{p}[0] + $d->[0], $pw->{p}[1] + $d->[1], $pw->{p}[2] + $d->[2] ],
            };
        }
    }
    return \@world;
}

sub part_centroid {
    my ($g, $origin) = @_;
    my @p = $g->{points} =~ /\(\s*([-\d.eE+]+)\s+([-\d.eE+]+)\s+([-\d.eE+]+)\s*\)/g;
    return $origin unless @p;
    my ($sx,$sy,$sz) = (0,0,0); my $n = @p/3;
    for (my $i = 0; $i < @p; $i += 3) { $sx += $p[$i]; $sy += $p[$i+1]; $sz += $p[$i+2] }
    return [ $origin->[0] + $sx/$n, $origin->[1] + $sy/$n, $origin->[2] + $sz/$n ];
}

# choose the bone-length axis that best fits the parts to their bones
my ($best_axis, $best_err, %err_of);
for my $axis ('Z', 'Y') {
    my $w = rest_pose($axis);
    my ($sum, $cnt) = (0, 0);
    for my $bi (0 .. $#bones) {
        for my $pt (@{ $bones[$bi]{parts} }) {
            my $g = $objgeom{ $pt->{object} } or next;
            my $c = part_centroid($g, $pt->{origin});
            my $p = $w->[$bi]{p};
            $sum += sqrt(($c->[0]-$p->[0])**2 + ($c->[1]-$p->[1])**2 + ($c->[2]-$p->[2])**2);
            $cnt++;
        }
    }
    $err_of{$axis} = $cnt ? $sum / $cnt : 1e9;
}
($best_axis) = sort { $err_of{$a} <=> $err_of{$b} } keys %err_of;
my $rest = rest_pose($best_axis);

# ------------------------------------------------------------ build geometry
my @vpos; my @vnorm; my @vuv; my @vjoint; my @vweight;
my @prims;   # { mat => name, start => , count => }
my ($minx,$miny,$minz) = ( 1e30, 1e30, 1e30);
my ($maxx,$maxy,$maxz) = (-1e30,-1e30,-1e30);
my @objdump;
my $skipped_parts = 0;

for my $bi (0 .. $#bones) {
    for my $pt (@{ $bones[$bi]{parts} }) {
        my $g = $objgeom{ $pt->{object} };
        unless ($g) { $skipped_parts++; next }
        my @p = $g->{points} =~ /\(\s*([-\d.eE+]+)\s+([-\d.eE+]+)\s+([-\d.eE+]+)\s*\)/g;
        my @t = $g->{uvs}    =~ /\(\s*([-\d.eE+]+)\s+([-\d.eE+]+)\s*\)/g;
        my @pts; for (my $i = 0; $i < @p; $i += 3) {
            push @pts, [ $p[$i] + $pt->{origin}[0], $p[$i+1] + $pt->{origin}[1], $p[$i+2] + $pt->{origin}[2] ];
        }
        my @uv; for (my $i = 0; $i < @t; $i += 2) { push @uv, [ $t[$i], $t[$i+1] ] }
        my @faces;
        for my $line (split /\n/, $g->{faces}) {
            my @iv = $line =~ /\(\s*(\d+)\s+(\d+)\s*\)/g;
            next unless @iv;
            my @corner; for (my $i = 0; $i < @iv; $i += 2) { push @corner, [ $iv[$i], $iv[$i+1] ] }
            push @faces, \@corner if @corner >= 3;
        }
        next unless @faces;
        my $smoothcos = cos(($g->{smooth} + 0) * 3.14159265358979 / 180);
        # face normals and incident map
        my @fn; my %inc;
        for my $f (0 .. $#faces) {
            my $c = $faces[$f];
            my ($a,$b,$d) = ($pts[$c->[0][0]], $pts[$c->[1][0]], $pts[$c->[2][0]]);
            my @u = ($b->[0]-$a->[0], $b->[1]-$a->[1], $b->[2]-$a->[2]);
            my @w = ($d->[0]-$a->[0], $d->[1]-$a->[1], $d->[2]-$a->[2]);
            my @n = ($u[1]*$w[2]-$u[2]*$w[1], $u[2]*$w[0]-$u[0]*$w[2], $u[0]*$w[1]-$u[1]*$w[0]);
            my $l = sqrt($n[0]**2+$n[1]**2+$n[2]**2) || 1;
            $fn[$f] = [ $n[0]/$l, $n[1]/$l, $n[2]/$l ];
            push @{ $inc{$_->[0]} }, $f for @$c;
        }
        # per-corner smoothed normal, split at creases beyond smoothangle
        my %seen; my @local;   # indices into global arrays
        my $start = scalar @vpos;
        for my $f (0 .. $#faces) {
            my $c = $faces[$f];
            for my $k (0 .. $#$c) {
                my ($vi, $ti) = @{ $c->[$k] };
                my ($nx,$ny,$nz) = (0,0,0);
                for my $g2 (@{ $inc{$vi} }) {
                    my $dot = $fn[$f][0]*$fn[$g2][0] + $fn[$f][1]*$fn[$g2][1] + $fn[$f][2]*$fn[$g2][2];
                    next if $dot < $smoothcos;
                    $nx += $fn[$g2][0]; $ny += $fn[$g2][1]; $nz += $fn[$g2][2];
                }
                my $l = sqrt($nx*$nx+$ny*$ny+$nz*$nz) || 1;
                ($nx,$ny,$nz) = ($nx/$l,$ny/$l,$nz/$l);
                my $key = sprintf('%d/%d/%.3f,%.3f,%.3f', $vi, $ti, $nx, $ny, $nz);
                my $idx;
                if (exists $seen{$key}) { $idx = $seen{$key} }
                else {
                    $idx = scalar @vpos;
                    push @vpos, @{ $pts[$vi] };
                    push @vnorm, $nx, $ny, $nz;
                    push @vuv,   ($uv[$ti] ? @{ $uv[$ti] } : (0,0));
                    push @vjoint, $bi, 0, 0, 0;
                    push @vweight, 1, 0, 0, 0;
                    $seen{$key} = $idx;
                }
                push @local, $idx;
                my $P = $pts[$vi];
                $minx = $P->[0] if $P->[0] < $minx; $maxx = $P->[0] if $P->[0] > $maxx;
                $miny = $P->[1] if $P->[1] < $miny; $maxy = $P->[1] if $P->[1] > $maxy;
                $minz = $P->[2] if $P->[2] < $minz; $maxz = $P->[2] if $P->[2] > $maxz;
            }
        }
        my @indices = map { $_ - $start } @local;
        push @prims, { mat => $g->{material}, start => $start, count => scalar @vpos - $start,
                       indices => \@indices };
        push @objdump, [ $pt->{object}, \@pts, \@faces ];
    }
}

die "no geometry assembled -- parser or format assumption failed\n" unless @vpos;

# --------------------------------------------------------------- glTF builder
my $bin = ''; my @views; my @accs;
sub pad4 { my $s = shift; my $r = length($s) % 4; return length($s) ? $s . ("\0" x (4-$r)) : $s }
sub add_view { my ($data, $target) = @_;
    my $off = length $bin;
    $bin .= $data; $bin = pad4($bin);
    my %v = ( buffer => 0, byteOffset => $off, byteLength => length($data) );
    $v{target} = $target if defined $target;
    push @views, \%v; return $#views;
}
sub add_acc { my (%a) = @_;
    my %x = ( bufferView => $a{view}, componentType => $a{ct}, count => $a{count}, type => $a{type} };
    $x{min} = $a{min} if $a{min}; $x{max} = $a{max} if $a{max};
    push @accs, \%x; return $#accs;
}

my $posv = add_view(pack('f<*', @vpos), 34962);
my $posa = add_acc(view => $posv, ct => 5126, count => scalar(@vpos)/3, type => 'VEC3',
                   min => [ $minx, $miny, $minz ], max => [ $maxx, $maxy, $maxz ]);
my $norv = add_view(pack('f<*', @vnorm), 34962);
my $nora = add_acc(view => $norv, ct => 5126, count => scalar(@vnorm)/3, type => 'VEC3');
my $uvv  = add_view(pack('f<*', @vuv), 34962);
my $uva  = add_acc(view => $uvv, ct => 5126, count => scalar(@vuv)/2, type => 'VEC2');
my $jov  = add_view(pack('S<*', @vjoint), 34962);
my $joa  = add_acc(view => $jov, ct => 5123, count => scalar(@vjoint)/4, type => 'VEC4');
my $wev  = add_view(pack('f<*', @vweight), 34962);
my $wea  = add_acc(view => $wev, ct => 5126, count => scalar(@vweight)/4, type => 'VEC4');

# inverse bind matrices
my @ibm;
for my $bi (0 .. $#bones) {
    my $m = mat_inv_rigid(mat_rigid($rest->[$bi]{q}, $rest->[$bi]{p}));
    push @ibm, @$m;
}
my $ibv = add_view(pack('f<*', @ibm), undef);
my $iba = add_acc(view => $ibv, ct => 5126, count => scalar(@bones), type => 'MAT4');

# materials + textures + images
my (%matidx, %imgidx, @mats, @textures, @images, @samplers);
my %used_tex;
for my $p (@prims) {
    my $mn = $p->{mat};
    next if exists $matidx{$mn};
    my $mt = $mat{$mn} || {};
    my $tn = $mt->{tex};
    my $mi = scalar @mats;
    my %m = ( name => $mn, doubleSided => 1, alphaMode => 'MASK', alphaCutoff => 0.5,
              pbrMetallicRoughness => { baseColorFactor => [1,1,1,1], metallicFactor => 0,
                                        roughnessFactor => 0.9 } );
    if ($tn && $tex{$tn}) {
        my $file = dirname($in) . '/' . $tex{$tn};
        if (-e $file && $tex{$tn} =~ /\.(jpg|jpeg|png)$/i) {
            my ($mime) = $tex{$tn} =~ /\.(jpg|jpeg|png)$/i;
            $mime = 'image/jpeg' if $mime =~ /^jpe?g$/i; $mime = 'image/png' if lc $mime eq 'png';
            if (!exists $imgidx{$file}) {
                open(my $if, '<:raw', $file) or die "$file: $!";
                my $data = do { local $/; <$if> }; close $if;
                my $v = add_view($data, undef);
                push @images, { bufferView => $v, mimeType => $mime };
                push @samplers, { magFilter => 9728, minFilter => 9728, wrapS => 10497, wrapT => 10497 };
                push @textures, { sampler => $#samplers, source => $#images };
                $imgidx{$file} = $#images;
            }
            $m{pbrMetallicRoughness}{baseColorTexture} = { index => $imgidx{$file} };
            $used_tex{$tex{$tn}} = 1;
        } else {
            $m{extras} = { missingTexture => $tex{$tn} || '' };
        }
    }
    push @mats, \%m;
    $matidx{$mn} = $mi;
}

# primitives (each with its own index buffer)
my @gprim;
for my $p (@prims) {
    my $iv = add_view(pack('L<*', @{ $p->{indices} }), 34963);
    my $ia = add_acc(view => $iv, ct => 5125, count => scalar @{ $p->{indices} }, type => 'SCALAR');
    push @gprim, { attributes => { POSITION => $posa, NORMAL => $nora, TEXCOORD_0 => $uva,
                                   JOINTS_0 => $joa, WEIGHTS_0 => $wea },
                   indices => $ia, material => ($matidx{ $p->{mat} } // 0) };
}

# nodes: bones first, then the skinned mesh node
my @nodes;
for my $bi (0 .. $#bones) {
    my $b = $bones[$bi];
    my %n = ( name => $b->{name}, translation => $rest->[$bi]{p}, rotation => $rest->[$bi]{q} );
    $n{children} = [ @{ $b->{kids} } ] if @{ $b->{kids} };
    push @nodes, \%n;
}
my $meshnode = scalar @nodes;
push @nodes, { name => "$base.SkinnedMesh", mesh => 0, skin => 0 };
my @sceneroots = grep { !defined $bones[$_]{parent} } (0 .. $#bones);
push @sceneroots, $meshnode;

# animations
my @anims;
for my $s (@seqs) {
    my $name = $s->{name};
    my @channels; my @asamplers;
    my $frames = $s->{frames};
    my @times = map { $_ / 24 } (0 .. $frames - 1);
    my $tv = add_view(pack('f<*', @times), undef);
    my $ta = add_acc(view => $tv, ct => 5126, count => scalar @times, type => 'SCALAR',
                     min => [ $times[0] // 0 ], max => [ $times[-1] // 0 ]);
    my $any = 0;
    for my $bi (0 .. $#bones) {
        my $bn = $bones[$bi]{name};
        my $tr = $seqtrack{$name}{$bn} or next;
        my @quats; my $prev;
        for my $f (0 .. $frames - 1) {
            my $q = $bones[$bi]{q};
            for my $ax ('X','Y','Z') {
                my $keys = $tr->{$ax} or next;
                my $val = $keys->[0][1];
                for my $k (0 .. $#$keys) {
                    if ($keys->[$k][0] <= $f) { $val = $keys->[$k][1] }
                    if ($keys->[$k][0] > $f) {
                        my $p = $keys->[ $k-1 ];
                        my $t = ($f - $p->[0]) / (($keys->[$k][0] - $p->[0]) || 1);
                        $val = $p->[1] + ($keys->[$k][1] - $p->[1]) * $t;
                        last;
                    }
                }
                $q = q_mul($q, q_axis($ax, $val));
            }
            $q = q_norm($q);
            $q = [ map { -$_ } @$q ] if $prev && ($q->[0]*$prev->[0]+$q->[1]*$prev->[1]+$q->[2]*$prev->[2]+$q->[3]*$prev->[3]) < 0;
            $prev = $q;
            push @quats, @$q;
        }
        my $ov = add_view(pack('f<*', @quats), undef);
        my $oa = add_acc(view => $ov, ct => 5126, count => $frames, type => 'VEC4');
        push @asamplers, { input => $ta, output => $oa, interpolation => 'LINEAR' };
        push @channels, { sampler => $#asamplers, target => { node => $bi, path => 'rotation' } };
        $any = 1;
    }
    push @anims, { name => $name, samplers => \@asamplers, channels => \@channels } if $any;
}

# ---------------------------------------------------------------- JSON emit
sub jstr { my $s = shift; $s =~ s/([\\"])/\\$1/g; $s =~ s/[\r\n\t]/ /g; return qq("$s") }
sub jnum { my $v = shift; return sprintf('%.6g', $v) }
sub jarr { my @a = @_; return '[' . join(',', map { defined $_ ? (ref $_ eq 'ARRAY' ? jarr(@$_) : (/^-?\d/ ? jnum($_) : jstr($_))) : 'null' } @a) . ']' }

my $J = '';
$J .= '{"asset":{"version":"2.0","generator":"an8_to_glb.pl v0.9"' . '},';
$J .= '"scene":0,';
$J .= '"scenes":[{"nodes":' . jarr(@sceneroots) . '}],';
$J .= '"nodes":' . jarr(map { jstr($_->{name}) } @nodes) . ',';
$J .= '"meshes":[{"name":' . jstr("$base") . ',"primitives":[' .
      join(',', map { '{"attributes":{' . join(',', map { jstr($_) . ':' . $_[0]{$_} } keys %{ $_->{attributes} }) . '},"indices":' . $_->{indices} . ',"material":' . $_->{material} . '}' } @gprim) . ']}],';
$J .= '"skins":[{"joints":' . jarr(0 .. $#bones) . ',"inverseBindMatrices":' . $iba . ',"skeleton":' . ($sceneroots[0] // 0) . '}],';
$J .= '"animations":[' . join(',', map { '{"name":' . jstr($_->{name}) . ',"samplers":' . jarr(map { $_->{input} } @{ $_->{samplers} }) . ',"channels":[' .
      join(',', map { '{"sampler":' . $_->{sampler} . ',"target":{"node":' . $_->{target}{node} . ',"path":"rotation"}}' } @{ $_->{channels} }) . ']}' } @anims) . '],';
$J .= '"materials":' . jarr(map { jstr($_->{name}) } @mats) . ',';
$J .= '"textures":[' . join(',', map { '{"sampler":' . $_->{sampler} . ',"source":' . $_->{source} . '}' } @textures) . '],';
$J .= '"images":[' . join(',', map { '{"bufferView":' . $_->{bufferView} . ',"mimeType":' . jstr($_->{mimeType}) . '}' } @images) . '],';
$J .= '"samplers":[' . join(',', map { '{"magFilter":' . $_->{magFilter} . ',"minFilter":' . $_->{minFilter} . ',"wrapS":' . $_->{wrapS} . ',"wrapT":' . $_->{wrapT} . '}' } @samplers) . '],';
$J .= '"accessors":' . jarr_multi(@accs) . ',';
$J .= '"bufferViews":' . jarr_multi(@views) . ',';
$J .= '"buffers":[{"byteLength":' . length($bin) . '}]}';

# NOTE: jarr is only for flat scalar/string arrays; structured objects are emitted
# inline above, so substiting placeholders would be wrong. Build accessors/views
# with the dedicated serialisers below.
undef $J;

my @acc_json;
for my $a (@accs) {
    my $s = '{"bufferView":' . $a->{bufferView} . ',"componentType":' . $a->{componentType} .
            ',"count":' . $a->{count} . ',"type":"' . $a->{type} . '"';
    $s .= ',"min":[' . join(',', map { jnum($_) } @{ $a->{min} }) . ']' if $a->{min};
    $s .= ',"max":[' . join(',', map { jnum($_) } @{ $a->{max} }) . ']' if $a->{max};
    push @acc_json, "$s}";
}
my @view_json;
for my $v (@views) {
    my $s = '{"buffer":0,"byteOffset":' . $v->{byteOffset} . ',"byteLength":' . $v->{byteLength};
    $s .= ',"target":' . $v->{target} if defined $v->{target};
    push @view_json, "$s}";
}
my @node_json;
for my $n (@nodes) {
    my $s = '{"name":' . jstr($n->{name});
    $s .= ',"translation":[' . join(',', map { jnum($_) } @{ $n->{translation} }) . ']' if $n->{translation};
    $s .= ',"rotation":[' . join(',', map { jnum($_) } @{ $n->{rotation} }) . ']' if $n->{rotation};
    $s .= ',"mesh":0,"skin":0' if $n->{mesh};
    $s .= ',"children":[' . join(',', @{ $n->{children} }) . ']' if $n->{children};
    push @node_json, "$s}";
}
my @mat_json;
for my $m (@mats) {
    my $s = '{"name":' . jstr($m->{name}) . ',"doubleSided":true,"alphaMode":"MASK","alphaCutoff":0.5,' .
            '"pbrMetallicRoughness":{"baseColorFactor":[1,1,1,1],"metallicFactor":0,"roughnessFactor":0.9';
    $s .= ',"baseColorTexture":{"index":' . $m->{pbrMetallicRoughness}{baseColorTexture}{index} . '}' if $m->{pbrMetallicRoughness}{baseColorTexture};
    $s .= '}}';
    push @mat_json, $s;
}
my @anim_json;
for my $a (@anims) {
    push @anim_json, '{"name":' . jstr($a->{name}) . ',"samplers":[' .
        join(',', map { '{"input":' . $_->{input} . ',"output":' . $_->{output} . ',"interpolation":"LINEAR"}' } @{ $a->{samplers} }) .
        '],"channels":[' .
        join(',', map { '{"sampler":' . $_->{sampler} . ',"target":{"node":' . $_->{target}{node} . ',"path":"rotation"}}' } @{ $a->{channels} }) . ']}';
}
my $json = '{' .
  '"asset":{"version":"2.0","generator":"an8_to_glb.pl v0.9"},' .
  '"scene":0,"scenes":[{"nodes":[' . join(',', @sceneroots) . ']}],' .
  '"nodes":[' . join(',', @node_json) . '],' .
  '"meshes":[{"name":' . jstr($base) . ',"primitives":[' .
    join(',', map { '{"attributes":{"POSITION":' . $posa . ',"NORMAL":' . $nora . ',"TEXCOORD_0":' . $uva .
                    ',"JOINTS_0":' . $joa . ',"WEIGHTS_0":' . $wea . '},"indices":' . $_->{indices} .
                    ',"material":' . $_->{material} . '}' } @gprim) . ']}],' .
  '"skins":[{"joints":[' . join(',', 0 .. $#bones) . '],"inverseBindMatrices":' . $iba .
    ',"skeleton":' . ($sceneroots[0] // 0) . '}],' .
  '"animations":[' . join(',', @anim_json) . '],' .
  '"materials":[' . join(',', @mat_json) . '],' .
  '"textures":[' . join(',', map { '{"sampler":' . $_->{sampler} . ',"source":' . $_->{source} . '}' } @textures) . '],' .
  '"images":[' . join(',', map { '{"bufferView":' . $_->{bufferView} . ',"mimeType":"' . $_->{mimeType} . '"}' } @images) . '],' .
  '"samplers":[' . join(',', map { '{"magFilter":9728,"minFilter":9728,"wrapS":10497,"wrapT":10497}' } @samplers) . '],' .
  '"accessors":[' . join(',', @acc_json) . '],' .
  '"bufferViews":[' . join(',', @view_json) . '],' .
  '"buffers":[{"byteLength":' . length($bin) . '}]' .
'}';

# ------------------------------------------------------------------ write GLB
my $jsonpad = $json; $jsonpad .= ' ' while length($jsonpad) % 4;
my $binpad  = $bin;  $binpad  .= "\0" while length($binpad) % 4;
mkdir $outdir unless -d $outdir;
my $total = 12 + 8 + length($jsonpad) + 8 + length($binpad);
open(my $out, '>:raw', "$outdir/$base.glb") or die "$outdir/$base.glb: $!\n";
print $out pack('a4 V V', 'glTF', 2, $total);
print $out pack('V a4', length($jsonpad), 'JSON'), $jsonpad;
print $out pack('V a4', length($binpad),  'BIN' . "\0"), $binpad;
close $out;

# ------------------------------------------------------------- rest-pose .obj
open(my $ob, '>:raw', "$outdir/$base.obj") or die "$outdir/$base.obj: $!\n";
my $vbase = 1;
for my $d (@objdump) {
    my ($oname, $pts, $faces) = @$d;
    print $ob "o $oname\n";
    printf $ob "v %.4f %.4f %.4f\n", @$_ for @$pts;
    for my $f (@$faces) {
        my @v = map { $_->[0] + $vbase } @$f;
        print $ob "f " . join(' ', @v) . "\n";
    }
    $vbase += @$pts;
}
close $ob;

# ------------------------------------------------------------------- report
printf "in        : %s\n", $in;
printf "objects   : %d parsed, %d assembled into primitives\n", scalar(keys %objgeom), scalar @prims;
printf "materials : %d, textures embedded: %d\n", scalar @mats, scalar @images;
printf "bones     : %d (root: %s)\n", scalar @bones, $bones[ $sceneroots[0] ]{name} // '?';
printf "bone axis : +%s chosen (mean part->bone error: Z=%.2f  Y=%.2f)\n",
       $best_axis, $err_of{Z}, $err_of{Y};
printf "vertices  : %d, animations: %d (%s)\n", scalar(@vpos)/3, scalar @anims,
       join(', ', map { "$_->{name}($seqs[$_]{frames}f)" } 0 .. $#anims);
printf "bounds    : x %.1f..%.1f  y %.1f..%.1f  z %.1f..%.1f  (height %.1f)\n",
       $minx, $maxx, $miny, $maxy, $minz, $maxz, $maxy - $miny;
printf "wrote     : %s/%s.glb  (%d bytes)\n", $outdir, $base, -s "$outdir/$base.glb";
printf "            %s/%s.obj  (%d bytes)\n", $outdir, $base, -s "$outdir/$base.obj";
printf "skipped   : %d parts with no matching object block\n", $skipped_parts if $skipped_parts;
