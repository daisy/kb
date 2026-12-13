module Jekyll
  module WCAGFilter
    def wcag_link(input, site, page, depth)
      path = ''
      depth.times do 
      	path = path + '../'
      end
      lang = page['language'];
      "<span class=\"wcag-level\">[<a href=\"" + path + "conformance/wcag/" + site['data'][lang]['sc'][input]['id'] + ".html\">WCAG " + input + " - " + site['data'][lang]['sc'][input]['level'] + "</a>]</span>"
    end
  end
end

Liquid::Template.register_filter(Jekyll::WCAGFilter)
