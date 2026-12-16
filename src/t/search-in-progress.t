use strict;
use warnings;

use Test2::Bundle::Extended;
use Test2::Plugin::NoWarnings;

use FindBin qw($Bin);
use Template;

# The in-progress notice carries the hooks grepcpan.js needs to refresh the page;
# a finished search carries none, so the refresh stops.
my $tt = Template->new(
    INCLUDE_PATH => "$Bin/../views",
    START_TAG    => quotemeta('<%'),
    END_TAG      => quotemeta('%>'),
    ANYCASE      => 1,
) or die Template->error;

sub render {
    my ($in_progress) = @_;
    my $out = '';
    $tt->process(
        '_display.tt',
        {
            subview    => 'show-ls',
            show_sumup => 1,
            search     => 'foo',
            page       => 1,
            query      => {
                search_in_progress => $in_progress,
                match              => { distros => 2, files => 3 },
                results            => [],
            },
        },
        \$out
    ) or die $tt->error;
    return $out;
}

my $running = render(1);
like $running,
    qr{<p class="gc-notice" role="status" data-search-in-progress data-refresh-seconds="5">},
    'the in-progress notice asks for a refresh every 5 seconds';
like $running, qr{<span data-refresh-countdown aria-live="off">},
    'the countdown is not announced every second';

my $done = render(0);
unlike $done, qr{data-search-in-progress},
    'a finished search does not refresh';

done_testing;
