use strict;
use warnings;

use Test2::Bundle::Extended;

use FindBin    qw($Bin);
use File::Find ();

# Every script or stylesheet a template loads from another origin is pinned by
# Subresource Integrity: a sha384 integrity attribute and crossorigin="anonymous".
my @templates;
File::Find::find( sub { push @templates, $File::Find::name if /\.tt\z/ },
    "$Bin/../views" );

my $remote = 0;
for my $file ( sort @templates ) {
    open my $fh, '<', $file or die "open $file: $!";
    my $tt = do { local $/; <$fh> };
    close $fh;
    ( my $name = $file ) =~ s{.*/views/}{};
    for my $tag (
        $tt =~ m{(<(?:script|link)\b[^>]*\s(?:src|href)="https?://[^>]*>)}gi )
    {
        next
            if $tag =~ m{^<link\b}i
            && $tag !~ m{\srel="(?:stylesheet|preload|modulepreload)"}i;
        ++$remote;
        like $tag, qr{\sintegrity="sha384-[A-Za-z0-9+/]{64}"},
            "$name: integrity on $tag";
        like $tag, qr{\scrossorigin="anonymous"},
            "$name: crossorigin on $tag";
    }
}
ok $remote, 'the templates load at least one remote resource';

done_testing;
