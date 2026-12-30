use strict;
use warnings;
use Cwd;
use File::Basename qw(dirname);
use File::Copy;
use File::Copy::Recursive qw(dircopy);
use File::Find;
use File::Path qw(make_path remove_tree);
use File::Slurper qw(read_text);
use List::Util qw(any);
use Time::Piece;

my $root_dir = getcwd() . '/';
my $site_dir = $root_dir . '_site/publishing/docs/';
my $epub_dir = $root_dir . 'kb_pub/';
my $content_dir = $epub_dir . 'EPUB/';

if (-d $epub_dir) {
	remove_tree($epub_dir, { keep_root => 1 });
} else {
	make_path($epub_dir);
}

make_path($content_dir);

my @manifest;
my @spine;
my $counter = 1;

my @content_dirs = ('', 'conformance', 'css', 'epub', 'fxl', 'html', 'metadata', 
			'navigation', 'script', 'sync-media', 'text-to-speech', 'new', 
			'reporting', 'contribute', 'glossary');

foreach my $dir (@content_dirs) {
	# process the content
	find({
			wanted => \&process_file,
			preprocess => \&root_files
		},
		$site_dir . $dir
	);
}


# write the nav doc
# - must occur before copying the css/js/fonts or they will get processed into the toc

my $nav_file = $content_dir . 'nav.html';

my $toc_nav = create_nav_doc();

my $nav = <<"NAV";
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" xml:lang="en">
<head>
	<title>Navigation document</title>
</head>
<body>
	<nav id="toc" epub:type="toc">
		<h2>Table of contents</h2>
		<ol>
		$toc_nav
		</ol>
	</nav>
</body>
</html>
NAV

print_file($nav_file, $nav);

push @manifest, '<item id="nav" href="nav.html" media-type="application/xhtml+xml" properties="nav" />';


my @res_dirs = ($root_dir . 'css', $root_dir . 'js', $root_dir . 'fonts', $site_dir . 'graphics');

foreach my $dir (@res_dirs) {
	my $res_dir = $dir . '/';
	find(\&process_file, $res_dir);
}

# write the package document

my $modified = gmtime->datetime . 'Z';

my $pkg_doc = <<"PKG";
<package xmlns="http://www.idpf.org/2007/opf" xmlns:dc="http://purl.org/dc/elements/1.1/" version="3.0" unique-identifier="kb" xml:lang="en">
	<metadata>
		<dc:title>DAISY Accessible Knowledge Base</dc:title>
		<dc:identifier id="kb">https://kb.daisy.org/</dc:identifier>
		<dc:language>en</dc:language>
		<meta property="dcterms:modified">${modified}</meta>
	</metadata>
	<manifest>
		@manifest
	</manifest>
	<spine>
		@spine
	</spine>
</package>
PKG

print_file($content_dir . '/package.opf', $pkg_doc);

# write the mimetype

my $mimetype = 'application/epub+zip';

print_file($epub_dir . '/mimetype', $mimetype);

# write the container.xml

make_path($epub_dir . 'META-INF/');

my $container = <<"CONTAINER";
<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
   <rootfiles>
      <rootfile
          full-path="EPUB/package.opf"
          media-type="application/oebps-package+xml" />
   </rootfiles>
</container>
CONTAINER

print_file($epub_dir . 'META-INF/container.xml', $container);





sub root_files {
	
	my $top_dir = $File::Find::topdir . '/';
	
	my @roots = grep { /^(index|overview)\.html/i } @_;
	
	my @others;
	
	if ($top_dir eq $site_dir) {
		@others = grep { !/^(index|overview)\.html/i and -f $_ } @_;
	}
	
	else {
		@others = grep { !/^(index|overview)\.html/i } @_;
	}
	
	return (sort(@roots), sort(@others));
}




sub process_file {
	
	return unless -f $_;
	
	my $src = $File::Find::name;
	my $path = $src;
	
	if ($path =~ m#kb/(css|js|fonts)#i) {
		$path =~ s#$root_dir#common/#i;
	}
	
	else {
		$path =~ s/$site_dir//i;
	}
	
	(my $ext = lc($path)) =~ s/.*\.//;
	
	my $isHTML = ($ext eq 'html') ? 1 : 0;
	my $isCSS = ($ext eq 'css') ? 1 : 0;
	
	my $media_type = 'application/xhtml+xml';
	
	if (!$isHTML) {
		if ($ext eq 'png') {
			$media_type = 'image/png';
		}
		
		elsif ($ext eq 'jpg' || $ext eq 'jpeg') {
			$media_type = 'image/jpeg';
		}
		
		elsif ($isCSS) {
			$media_type = 'text/css';
		}
		
		elsif ($ext eq 'js') {
			$media_type = 'text/javascript';
		}
		
		elsif ($ext eq 'ttf') {
			$media_type = 'font/ttf';
		}
		
		elsif ($ext eq 'xml') {
			return;
		}
		
		else {
			$media_type = 'something/else';
		}
	}
	
	my $destination = $content_dir . $path;
	my $dest_dir = dirname($destination);
	
	make_path($dest_dir) unless -d $dest_dir;
	
	copy($src, $destination);
	
	if ($_ eq 'kb.css') {
		(my $src_css = $destination) =~ s/kb\.css/kb_src.css/is;
		rename($destination, $src_css);
		$destination = $src_css;
		$path =~ s/kb\.css/kb_src.css/is;
	}
	
	elsif ($_ eq 'kb_epub.css') {
		(my $new_css = $destination) =~ s/_epub\.css/.css/is;
		rename($destination, $new_css);
		$destination = $new_css;
		$path =~ s/_epub\.css/.css/is;
	}

	my $content = '';
	my $properties = '';
	
	if ($ext eq 'html' || $ext eq 'css') {
		$content = read_text($destination, 'UTF-8', 'auto');
		
		if ($ext eq 'html') {
			if ($content =~ /<script/) {
				$properties .= 'scripted';
			}
			
			if ($content =~ /<svg/) {
				$properties .= ' svg';
			}
			
			if ($content =~ /<math/) {
				$properties .= ' mathml';
			}
		}
		
		else {
			if ($content =~ /\@import url\('?http/) {
				$properties .= ' remote-resources';
			}
		}
	}
	
	if ($properties) {
		$properties =~ s/^\s+//;
		$properties = ' properties="' . $properties . '"';
	}
	
	push @manifest, '<item id="res' . $counter . '" href="' . $path . '" media-type="' . $media_type . '"' . $properties . '/>';
	
	if ($isHTML) {
		push @spine, '<itemref idref="res' . $counter . '"/>';
	}
	
	$counter++;
	
	if ($isHTML) {
		
		$content =~ s#<html#<html xmlns="http://www.w3.org/1999/xhtml" #is;
		$content =~ s#(<(link|meta|img|br|col|input)(\s*| [^>]+))>#$1 />#gis;
		$content =~ s#<a class="rss"(.*?)</a>##gis;
		
		my $dir_depth = ($path =~ tr#/##) - 1;
		my $rel_path = '';
		
		for my $i (0..$dir_depth) {
			$rel_path .= '../';
		}
		
		$content =~ s#(<[^>]+(src|href)=")/(js|css)#$1${rel_path}common/$3#gis;
		
		print_file($destination, $content);
	}
	
	elsif ($isCSS) {
		$content =~ s#src:\s+url\(/fonts/#src: url(../fonts/#gis;
		print_file($destination, $content);
	}
}



sub print_file {
	my ($file, $content) = @_;
	
	open(my $fh, '>:raw:encoding(UTF-8)', $file) or die "Could not open '$file': $!";
		print $fh $content;
	close($fh);

}



sub create_nav_doc {
	
	my @dir_tree;
	
	for (my $i = 1; $i < $#content_dirs + 1; $i++) {
		my $dir = get_directory_tree($content_dir . $content_dirs[$i]);
		push @dir_tree, $dir;
	}
	
	return build_list(\@dir_tree);
}

sub build_list {

	my @dir_tree = @{$_[0]};
	my $recurse = $_[1];
	
	my $nav_list = '';
	
	my @index = grep { (ref($_) eq '') && ($_ =~ m#/(index|overview)\.html#i) } @dir_tree;
	
	if (@index) {
	
		foreach my $path (@index) {
		
			my $is_index = ($path =~ /overview/i) ? 0 : 1;
			
			my $file = read_text($path, 'UTF-8', 'auto');
			
			my $title = 'Title not found';
			
			if ($file =~ m#<h2[^>]*>(.*?)</h2>#s) {
				$title = $1;
			}
			
			(my $href = $path) =~ s/$content_dir//i;
			
			$nav_list .= "\t" . '<li><a href="' . $href . '">' . $title . "</a>";
			
			if ($is_index and $recurse and (scalar(@dir_tree) > 1)) {
				$nav_list .= "\n<ol>\n";
			}
			
			else {
				$nav_list .= "</li>\n";
			}
		}
	}
	
	for my $path (@dir_tree) {
		
		if (ref($path) eq 'ARRAY') {
			$nav_list .= build_list($path, 1);
		}
		
		else {
			
			if ($path =~ m#/(index|overview)\.html#i) {
				next;
			}
			
			my $file = read_text($path, 'UTF-8', 'auto');
			
			my $title = 'Title not found';
			
			if ($file =~ m#<h2[^>]*>(.*?)</h2>#s) {
				$title = $1;
			}
			
			(my $href = $path) =~ s/$content_dir//i;
			
			$nav_list .= "\t" . '<li><a href="' . $href . '">' . $title . "</a></li>\n";
		}
	}
	
	if (@index) {
		if ($recurse and scalar(@dir_tree) > 1) {
			$nav_list .= "</ol>\n";
			$nav_list .= "</li>\n";
		}
	}
	
	return $nav_list;
}




sub get_directory_tree {

    my ($dir) = @_;
    
    opendir(my $dh, $dir) or die "Cannot open $dir: $!";
 	   my @entries = sort { (-d "$dir/$a") <=> (-d "$dir/$b") || $a cmp $b } grep { $_ ne '.' && $_ ne '..' } readdir($dh);
    closedir($dh);

    my @tree;
    
    for my $entry (@entries) {
        
        my $full_path = $dir . '/' . $entry;
        
        if (-d $full_path) {
            
            my $tree_part = get_directory_tree($full_path);
            
            if ($tree_part) {
            	push @tree, $tree_part;
            }
        }
        
        else {
            push @tree, $full_path;
        }
    }
    
    return \@tree;
}
