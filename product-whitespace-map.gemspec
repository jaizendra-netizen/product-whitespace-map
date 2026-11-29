# frozen_string_literal: true

Gem::Specification.new do |s|
  s.name = 'product-whitespace-map'
  s.version = '1.0.0'
  s.summary = 'Show which products each account in your own list owns, the gaps between them and the accounts missing the most'
  s.description = 'Ruby CLI and library: from a CSV of account and product pairs, count owners per product, list the owns-Q-but-not-P pairs, rank the accounts missing the most products and list the accounts that lack one chosen product. A gap is only a hole in your own list. Offline.'
  s.authors = ['OneGTMLab']
  s.homepage = 'https://www.onegtmlab.dev/tool-directory/crm/salesforce'
  s.license = 'MIT'
  s.required_ruby_version = '>= 2.7'
  s.files = Dir['lib/**/*.rb', 'bin/*', 'README.md', 'LICENSE']
  s.bindir = 'bin'
  s.executables = ['product-whitespace-map']
  s.add_dependency 'csv'
  s.metadata = {
    'source_code_uri' => 'https://github.com/jaizendra-netizen/product-whitespace-map'
  }
end
