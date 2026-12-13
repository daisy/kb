use strict;
use warnings;
use Cwd;
use File::Basename qw(dirname);
use File::Copy;
use File::Copy::Recursive qw(dircopy);
use File::Find;
use File::Path qw(make_path remove_tree);
use File::Slurper qw(read_text);
use Time::Piece;

my $root_dir = getcwd() . '/';
my $site_dir = $root_dir . '/_site/publishing/docs/';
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

# process the content
find(\&process_file, $site_dir);

# copy css
my $css_dir = $root_dir . 'css/';
find(\&process_file, $css_dir);

# copy js
my $js_dir = $root_dir . 'js/';
find(\&process_file, $js_dir);

# copy js
my $font_dir = $root_dir . 'fonts/';
find(\&process_file, $font_dir);

#write the package document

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



sub process_file {
	
	return unless -f $_;
	
	my $path = $File::Find::name;
	
	if ($path =~ m#kb/(css|js|fonts)#i) {
		$path =~ s#$root_dir#common/#i;
	}
	else {
		$path =~ s/$site_dir//i;
	}
	
	my $isHTML = ($path =~ /\.html$/i) ? 1 : 0;
	
	my $media_type = 'application/xhtml+xml';
	
	(my $ext = lc($path)) =~ s/.*\.//;
	
	if (!$isHTML) {
		if ($ext eq 'png') {
			$media_type = 'image/png';
		}
		
		elsif ($ext eq 'jpg' || $ext eq 'jpeg') {
			$media_type = 'image/jpeg';
		}
		
		elsif ($path eq 'css') {
			$media_type = 'text/css';
		}
		
		elsif ($path eq 'js') {
			$media_type = 'text/javascript';
		}
		
		elsif ($path eq 'tts') {
			$media_type = 'font/ttf';
		}
		
		else {
			$media_type = 'something/else';
		}
	}
	
	push @manifest, '<item id="res' . $counter . '" href="' . $path . '" media-type="' . $media_type . '"/>';
	
	if ($isHTML) {
		push @spine, '<itemref idref="res' . $counter . '"/>';
	}
	
	$counter++;
	
	my $destination = $content_dir . $path;
	my $dest_dir = dirname($destination);
	
	make_path($dest_dir) unless -d $dest_dir;
	
	copy($File::Find::name, $destination);
	
	if ($isHTML) {
		my $xhtml = read_text($destination);
		
		$xhtml =~ s#<html#<html xmlns="http://www.w3.org/1999/xhtml" #is;
		$xhtml =~ s#(<(link|meta|img|br|col|input)(\s*| [^>]+))>#$1 />#gis;
		
		my $dir_depth = ($path =~ tr#/##) - 1;
		my $rel_path = '';
		
		for my $i (0..$dir_depth) {
			$rel_path .= '../';
		}
		
		$xhtml =~ s#(<[^>]+(src|href)=")/(js|css|fonts)#$1${rel_path}common/$3#gis;
		
		print_file($destination, $xhtml);
	}
}



sub print_file {
	my ($file, $content) = @_;
	
	open(my $fh, '>:encoding(UTF-8)', $file) or die "Could not open '$file': $!";
		print $fh $content;
	close($fh);

}