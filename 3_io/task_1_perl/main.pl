use strict;
use warnings FATAL => 'utf8';
use utf8;
use Encode qw(decode FB_CROAK);
use File::Temp qw(tempfile);
use File::Basename qw(dirname);
use File::Spec;
binmode STDIN, ':encoding(UTF-8)';
binmode STDOUT, ':encoding(UTF-8)';
binmode STDERR, ':encoding(UTF-8)';

sub main {
    my @paths = @ARGV;
    if (!@paths) {
        for (1..3) {
            my $p = <STDIN>;
            defined $p or die "Expected manuscript, catalog and report paths\n";
            $p =~ s/\r?\n\z//;
            push @paths, $p;
        }
    }
    @paths == 3 or die "Usage: perl main.pl manuscript catalog report\n";
    my ($manuscript, $catalog, $report) = @paths;
    for my $input ($manuscript, $catalog) {
        my $same = File::Spec->rel2abs($input) eq File::Spec->rel2abs($report);
        $same ||= -e $report && (stat($input))[0] == (stat($report))[0] && (stat($input))[1] == (stat($report))[1];
        die "Input and report must differ\n" if $same;
    }
    open my $cat, '<:raw', $catalog or die "Cannot open catalog: $!\n";
    my (%known, %used, @order);
    my $line = 0;
    while (my $raw = <$cat>) {
        ++$line;
        my $text = eval { decode('UTF-8', $raw, FB_CROAK) };
        die "Catalog line $line: invalid UTF-8\n" if $@;
        $text =~ s/\r?\n\z//;
        $text =~ /\A([A-Za-z][A-Za-z0-9_]{0,31})\t([^\t\r\n]+)\z/
            or die "Catalog line $line: invalid entry\n";
        my $id = $1;
        die "Catalog line $line: duplicate id or too many entries\n" if $known{$id} || $line > 10000;
        $known{$id} = 1;
        push @order, $id;
    }
    close $cat or die "Catalog read error: $!\n";
    open my $src, '<:raw', $manuscript or die "Cannot open manuscript: $!\n";
    my ($out, $tmp) = tempfile('.fig-XXXXXXXX', DIR => dirname($report), UNLINK => 1);
    binmode $out, ':encoding(UTF-8)';
    my ($total, $missing, $unused) = (0, 0, 0);
    $line = 0;
    while (my $raw = <$src>) {
        ++$line;
        my $text = decode('UTF-8', $raw, FB_CROAK);
        while ($text =~ /\[\[fig:([A-Za-z][A-Za-z0-9_]{0,31})\]\]/g) {
            ++$total;
            if ($known{$1}) { $used{$1} = 1; }
            else { print {$out} "MISSING $1 $line\n" or die "Write error: $!\n"; ++$missing; }
        }
    }
    close $src or die "Manuscript read error: $!\n";
    for my $id (@order) {
        next if $used{$id};
        print {$out} "UNUSED $id\n" or die "Write error: $!\n";
        ++$unused;
    }
    print {$out} "OK\n" or die "Write error: $!\n" if !$missing && !$unused;
    close $out or die "Write error: $!\n";
    rename $tmp, $report or die "Cannot save report: $!\n";
    print "$total $missing $unused\n";
}
eval { main(); 1 } or do { print STDERR $@; exit 1; };
