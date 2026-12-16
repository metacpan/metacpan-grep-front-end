#!/usr/bin/env perl

# Checks the root DESIGN.md and design-system/tokens.css name the same colours, the two
# dark blocks of tokens.css are equal, every text colour reaches 4.5:1 on its
# backgrounds in both themes, components.css holds no raw colour or size and uses
# only defined tokens, gallery.html shows every colour, and the copies in
# src/public/design-system/ match (`make design-system`). Exit 0 clean, 1 on a
# problem. Run from the repo root.

use v5.36;

my $dir    = shift @ARGV // 'design-system';
my $public = shift @ARGV // 'src/public/design-system';
my $doc    = shift @ARGV // 'DESIGN.md';

# the runtime files `make design-system` copies into src/public/
my @RUNTIME = qw(tokens.css components.css theme.js);

# text token => the background tokens it is drawn on
my %PAIRS = (
    text           => [qw(bg surface surface-2 info-bg match-line-bg)],
    muted          => [qw(bg surface surface-2)],
    link           => [qw(bg surface surface-2)],
    'link-hover'   => [qw(bg surface surface-2)],
    accent         => [qw(bg surface)],
    'on-accent'    => [qw(accent)],
    surface        => [qw(link)],
    danger         => [qw(danger-bg surface)],
    success        => [qw(success-bg surface)],
    'match-text'   => [qw(match-bg)],
    'code-text'    => [qw(code-bg)],
    'syn-comment'  => [qw(code-bg)],
    'syn-keyword'  => [qw(code-bg)],
    'syn-string'   => [qw(code-bg)],
    'syn-number'   => [qw(code-bg)],
    'syn-function' => [qw(code-bg)],
    'syn-variable' => [qw(code-bg)],
    'bar-text'     => [qw(bar-bg)],
    'bar-muted'    => [qw(bar-bg)],
    'bar-accent'   => [qw(bar-bg)],
);

my @problems;

sub slurp ($path) {
    open( my $fh, '<', $path ) or die "cannot read $path: $!\n";
    local $/;
    return scalar <$fh>;
}

# The `name: "#hex"` entries of one front matter map (`colors:` or `colors-dark:`).
sub front_matter_colors ( $text, $map ) {
    my ($front) = $text =~ /\A---\n(.*?)\n---\n/s
        or die "DESIGN.md has no front matter\n";
    my ($body) = $front =~ /^\Q$map\E:\n((?:[ ]{2}.*\n)+)/m
        or die "DESIGN.md front matter has no $map map\n";
    return { $body =~ /^[ ]{2}([\w-]+):\s*"(#[0-9a-fA-F]{6})"/mg };
}

# The `--name: #hex;` entries of the CSS block opened by $selector.
sub css_block_colors ( $css, $selector ) {
    my $at = index( $css, "$selector {" );
    die "tokens.css has no `$selector` block\n" if $at < 0;
    my $open  = index( $css, '{', $at );
    my $close = index( $css, '}', $open );
    my $block = substr( $css, $open, $close - $open );
    return { $block =~ /--([\w-]+):\s*(#[0-9a-fA-F]{6})\s*;/g };
}

sub compare ( $label, $want, $got ) {
    for my $k ( sort keys %$want ) {
        if ( !exists $got->{$k} ) {
            push @problems, "$label: `$k` is missing";
        }
        elsif ( lc $got->{$k} ne lc $want->{$k} ) {
            push @problems,
                "$label: `$k` is $got->{$k}, expected $want->{$k}";
        }
    }
    for my $k ( sort grep { !exists $want->{$_} } keys %$got ) {
        push @problems, "$label: `$k` is extra";
    }
    return;
}

sub luminance ($hex) {
    my @rgb = map { hex($_) / 255 } $hex =~ /^#(..)(..)(..)$/;
    my @lin
        = map { $_ <= 0.03928 ? $_ / 12.92 : ( ( $_ + 0.055 ) / 1.055 )**2.4 }
        @rgb;
    return 0.2126 * $lin[0] + 0.7152 * $lin[1] + 0.0722 * $lin[2];
}

sub contrast ( $x, $y ) {
    my ( $hi, $lo ) = sort { $b <=> $a } luminance($x), luminance($y);
    return ( $hi + 0.05 ) / ( $lo + 0.05 );
}

my $design = slurp($doc);
my $css    = slurp("$dir/tokens.css");

my $light       = front_matter_colors( $design, 'colors' );
my $dark_delta  = front_matter_colors( $design, 'colors-dark' );
my $css_light   = css_block_colors( $css, ':root' );
my $css_dark_os = css_block_colors( $css, ':root:not([data-theme="light"])' );
my $css_dark    = css_block_colors( $css, ':root[data-theme="dark"]' );

compare( 'tokens.css :root vs DESIGN.md colors', $light, $css_light );
compare( 'tokens.css dark (toggle) vs DESIGN.md colors-dark',
    $dark_delta, $css_dark );
compare( 'tokens.css dark (OS setting) vs tokens.css dark (toggle)',
    $css_dark, $css_dark_os );

my %dark = ( %$light, %$dark_delta );
for my $theme ( [ light => $light ], [ dark => \%dark ] ) {
    my ( $name, $c ) = @$theme;
    for my $fg ( sort keys %PAIRS ) {
        for my $bg ( @{ $PAIRS{$fg} } ) {
            next unless $c->{$fg} && $c->{$bg};
            my $ratio = contrast( $c->{$fg}, $c->{$bg} );
            push @problems,
                sprintf( '%s: `%s` on `%s` is %.2f:1, below 4.5:1',
                $name, $fg, $bg, $ratio )
                if $ratio < 4.5;
        }
    }
}

# components.css: tokens only. A size is allowed in an @media query line.
my $components = slurp("$dir/components.css");
my $gallery    = slurp("$dir/gallery.html");
my %defined    = map { $_ => 1 } $css =~ /--([\w-]+)\s*:/g;
my $n          = 0;
for my $line ( split /\n/, $components ) {
    $n++;
    next if $line =~ m{^\s*(?:/\*|\*)};
    push @problems, "components.css:$n: raw colour, use a token"
        if $line =~ /#[0-9a-fA-F]{3,8}\b|\b(?:rgba?|hsla?)\(/;
    push @problems, "components.css:$n: raw size, use a token"
        if $line !~ /^\s*\@media/ && $line =~ /\b\d*\.?\d+(?:px|rem|em)\b/;
}
for my $file ( [ 'components.css' => $components ],
    [ 'gallery.html' => $gallery ] )
{
    my ( $name, $text ) = @$file;
    my %used = map { $_ => 1 } $text =~ /var\(--([\w-]+)/g;
    push @problems, "$name: `--$_` is not defined in tokens.css"
        for sort grep { !$defined{$_} } keys %used;
}
my %shown = map { $_ => 1 } $gallery =~ /var\(--([\w-]+)\)/g;
push @problems, "gallery.html: no swatch for `$_`"
    for sort grep { !$shown{$_} } keys %$light;

for my $file (@RUNTIME) {
    my $copy = "$public/$file";
    if ( !-e $copy ) {
        push @problems, "$copy is missing: run `make design-system`";
    }
    elsif ( slurp($copy) ne slurp("$dir/$file") ) {
        push @problems,
            "$copy differs from $dir/$file: run `make design-system`";
    }
}

say for @problems;
say sprintf(
    'design-system: %d colours, %d problems',
    scalar keys %$light,
    scalar @problems
);
exit( @problems ? 1 : 0 );
