#!/usr/bin/env perl

# Refuses a raw colour (#hex, rgb(), hsl()) in the templates and the stylesheets of
# src/: a colour comes from a design-system token. The legacy files below still
# carry raw colours; the list only shrinks. Exit 0 clean, 1 on a problem.

use v5.36;

# Files that keep their raw colours until the pages move to the design system.
my %LEGACY = map { $_ => 1 } qw(
    src/public/_assets/20250504161906-510a05c940bec575d4a5edfd45e2668f.css
    src/public/css/error.css
    src/public/css/grepcpan.css
    src/public/css/style.css
    src/public/static/css/font-awesome.min.css
    src/views/index.tt
);

my $RAW
    = qr/\#[0-9a-fA-F]{3}(?:[0-9a-fA-F]{3})?(?:[0-9a-fA-F]{2})?\b|\b(?:rgba?|hsla?)\(/;

sub files {
    my @all = split /\n/, `git ls-files src/views src/public`;
    die "git ls-files failed\n" if $?;
    return
        grep { m{\.(?:tt|css|html)$} && !m{^src/public/design-system/} } @all;
}

my @problems;
for my $file ( files() ) {
    open( my $fh, '<', $file ) or die "cannot read $file: $!\n";
    my $raw = 0;
    while ( my $line = <$fh> ) {
        next unless $line =~ $RAW;
        $raw++;
        push @problems, "$file:$.: raw colour, use a design-system token"
            unless $LEGACY{$file};
    }
    close $fh;
    push @problems, "$file has no raw colour left: remove it from %LEGACY"
        if $LEGACY{$file} && !$raw;
}
for my $file ( sort keys %LEGACY ) {
    push @problems, "$file is gone: remove it from %LEGACY" unless -e $file;
}

say for @problems;
say sprintf(
    'raw colours: %d legacy files, %d problems',
    scalar keys %LEGACY,
    scalar @problems
);
exit( @problems ? 1 : 0 );
