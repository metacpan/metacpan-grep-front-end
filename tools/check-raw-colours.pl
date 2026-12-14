#!/usr/bin/env perl

# Refuses a raw colour (#hex, rgb(), hsl()) in the templates and the stylesheets of
# src/: a colour comes from a design-system token. %LEGACY may name a file that
# still carries raw colours; it is empty, and stays so. Exit 0 clean, 1 on a problem.

use v5.36;

# Files allowed to keep raw colours (none since the pages use the design system).
my %LEGACY = map { $_ => 1 } qw();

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
