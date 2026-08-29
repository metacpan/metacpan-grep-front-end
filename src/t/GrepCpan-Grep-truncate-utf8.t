use v5.36;

use Test2::Bundle::Extended;
use Test2::Plugin::NoWarnings;

use Encode ();
use GrepCpan::Grep;

my $trunc = \&GrepCpan::Grep::_truncate_bytes_utf8_safe;

# Helper: assert the result is well-formed UTF-8 (strict decode does not die).
sub is_valid_utf8 ($bytes) {
    my $ok = eval { Encode::decode( 'UTF-8', $bytes, Encode::FB_CROAK() ); 1 };
    return $ok ? 1 : 0;
}

# ASCII shorter than the limit is returned untouched.
is $trunc->( 'hello', 250 ) => 'hello', 'short ASCII unchanged';

# Pure ASCII longer than the limit cuts at exactly $max bytes.
my $ascii = 'a' x 300;
is length( $trunc->( $ascii, 250 ) ) => 250, 'ASCII truncated to 250 bytes';

# A multibyte char straddling the cut boundary must not be split.
# 'é' is 2 bytes in UTF-8 (0xC3 0xA9). Pad so byte 250 lands mid-char.
{
    my $line = ( 'a' x 249 ) . Encode::encode( 'UTF-8', "\x{00E9}" x 20 );
    my $out  = $trunc->( $line, 250 );
    ok is_valid_utf8($out), 'boundary-splitting 2-byte char: result is valid UTF-8';
    ok length($out) <= 250, 'result stays within the byte budget';
    # The dangling lead byte 0xC3 must have been dropped, not kept.
    isnt substr( $out, -1 ), "\xC3", 'no trailing partial lead byte';
}

# 3-byte char (€ = 0xE2 0x82 0xAC) cut with only its lead byte inside.
{
    my $euro = Encode::encode( 'UTF-8', "\x{20AC}" );
    my $line = ( 'a' x 250 ) . $euro . ( 'b' x 50 );
    my $out  = $trunc->( $line, 251 );    # keeps 250 'a' + only 0xE2
    ok is_valid_utf8($out), '3-byte char split after lead byte: valid UTF-8';
    is $out => 'a' x 250, 'incomplete 3-byte sequence dropped entirely';
}

# A complete multibyte char ending exactly at the boundary is preserved.
{
    my $euro = Encode::encode( 'UTF-8', "\x{20AC}" );          # 3 bytes
    my $line = ( 'a' x 247 ) . $euro . ( 'b' x 50 );           # euro ends at byte 250
    my $out  = $trunc->( $line, 250 );
    ok is_valid_utf8($out), 'complete char at boundary: valid UTF-8';
    is length($out) => 250, 'complete char kept, full budget used';
    is substr( $out, -3 ) => $euro, 'trailing euro sign intact';
}

done_testing;
