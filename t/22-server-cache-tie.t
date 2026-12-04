use FindBin;
use lib "$FindBin::Bin/lib";
use Test2AndUtils;
use File::Temp;
use Git::Raw;
use Test::Mojo;
use Tie::Hash;
use v5.36;

# Stand-in for Tree::RB::XS, which is optional, so that the code using it is tested whether or
# not it is installed.  This must be loaded before the Server first creates a cache.
my @tied;
BEGIN {
   package Tree::RB::XS {
      our $VERSION= '0.25';
      our @ISA= ('Tie::StdHash');
      sub TIEHASH($class, %opts) { push @tied, \%opts; bless {}, $class }
   }
   $INC{'Tree/RB/XS.pm'}= __FILE__;
}
use CPAN::InGit;
use CPAN::InGit::Server;

my $dir= File::Temp->newdir;
my $repo= CPAN::InGit->new(repo => Git::Raw::Repository->init($dir, 1));
$repo->create_archive_tree('main');

for my $limit (undef, 5, 0) {
   @tied= ();
   my $t= Test::Mojo->new('Mojolicious');
   ok( lives { CPAN::InGit::Server->mount($t->app->routes->any('/'), $repo, app => $t->app,
         (tree_cache_limit => $limit)x!!defined $limit) },
      'mount with tree_cache_limit '.($limit // 'default') ) or note $@;
   is( \@tied, $limit // 1? [ { track_recent => 1, lookup_updates_recent => 1, recent_limit => $limit // 20 } ] : [],
      $limit // 1? 'cache uses Tree::RB::XS with the limit' : 'no limit, so a plain hash' );
   $t->get_ok('/main/modules/')->status_is(200);
}

done_testing;
