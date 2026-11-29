# frozen_string_literal: true

require 'open3'
require 'tmpdir'
require_relative '../lib/product_whitespace_map'

$failures = 0
$count = 0

def check(name, expected, actual)
  $count += 1
  return if expected == actual

  $failures += 1
  warn "FAIL #{name}: expected #{expected.inspect}, got #{actual.inspect}"
end

def raises(name, pattern)
  $count += 1
  yield
  $failures += 1
  warn "FAIL #{name}: no error raised"
rescue ArgumentError => e
  return if e.message.match?(pattern)

  $failures += 1
  warn "FAIL #{name}: message #{e.message.inspect} does not match #{pattern.inspect}"
end

W = ProductWhitespaceMap
ROOT = File.expand_path('..', __dir__)
BIN = File.join(ROOT, 'bin/product-whitespace-map')
SAMPLE = File.join(ROOT, 'sample.csv')

# Rounding: half up, 1 decimal.
check('pct 2/3', 66.7, W.pct(4, 6))
check('pct 1/8', 12.5, W.pct(1, 8))
check('pct 1/16 rounds half up', 6.3, W.pct(1, 16))
check('pct zero total', 0.0, W.pct(0, 0))

# The README example, counted by hand. 13 rows, 6 accounts, 4 products; "account 4,beta" repeats a pair: 12 distinct pairs.
# Account 1: Alpha Beta Gamma Delta; 2: Alpha Beta; 3: Alpha Gamma; 4: Beta; 5: Alpha; 6: Gamma Delta.
# Owners: Alpha 4 (66.7%), Beta 3 (50.0%), Gamma 3 (50.0%), Delta 2 (33.3%).
data = W.from_csv(File.read(SAMPLE))
res = W.analyze(data)
check('accounts and products', [6, 4], [res[:accounts], res[:products]])
check('rows and merged', [13, 1], [res[:rows], res[:merged]])
check('distinct pairs', 12, res[:pairs_distinct])
check('own every product', 1, res[:own_every])
check('product order', %w[Alpha Beta Gamma Delta], res[:per_product].map { |p| p[:label] })
check('owners', [4, 3, 3, 2], res[:per_product].map { |p| p[:owners] })
check('shares', [66.7, 50.0, 50.0, 33.3], res[:per_product].map { |p| p[:share] })
check('without', [2, 3, 3, 4], res[:per_product].map { |p| p[:without] })
check('first spelling shown for account 4', true, res[:missing].any? { |m| m[:account] == 'Account 4' })
# Owns Q, not P: Alpha (1,2,3,5) not Delta = 2,3,5 = 3; not Beta = 3,5 = 2; not Gamma = 2,5 = 2.
# Beta (1,2,4) not Delta 2,4 = 2; not Gamma 2,4 = 2; not Alpha 4 = 1. Gamma (1,3,6) not Beta 3,6 = 2; not Alpha 6 = 1; not Delta 3 = 1.
# Delta (1,6) not Alpha 6 = 1; not Beta 6 = 1; not Gamma = 0 (left out). 11 pairs in all, the top 10 shown.
check('pairs total', 11, res[:pairs_total])
check('pairs top', [['Alpha', 'Delta', 3], ['Alpha', 'Beta', 2], ['Alpha', 'Gamma', 2], ['Beta', 'Delta', 2]],
      res[:pairs].first(4).map { |x| [x[:owns], x[:not], x[:accounts]] })
check('pairs shown', 10, res[:pairs].size)
check('pairs cut off', false, res[:pairs].any? { |x| x[:owns] == 'Gamma' && x[:not] == 'Delta' })
check('pair with zero left out', false, res[:pairs].any? { |x| x[:owns] == 'Delta' && x[:not] == 'Gamma' })
# Missing: Account 4 and 5 own 1 (miss 3); 2, 3, 6 own 2 (miss 2); 1 owns 4 (miss 0).
check('missing order', [['Account 4', 3, 1], ['Account 5', 3, 1], ['Account 2', 2, 2], ['Account 3', 2, 2], ['Account 6', 2, 2], ['Account 1', 0, 4]],
      res[:missing].map { |m| [m[:account], m[:missing], m[:owned]] })

# Focus Delta: accounts 2, 3, 4, 5 own something else but not Delta; account 6 and 1 own Delta.
f = W.analyze(data, focus: 'DELTA')[:focus]
check('focus', ['Delta', 4], [f[:product], f[:total]])
check('focus list', [['Account 2', %w[Alpha Beta]], ['Account 3', %w[Alpha Gamma]], ['Account 4', %w[Beta]], ['Account 5', %w[Alpha]]],
      f[:list].map { |x| [x[:account], x[:owns]] })
raises('unknown focus', /unknown product "Omega"/) { W.analyze(data, focus: 'Omega') }

# Render text.
out = W.render(W.analyze(data, focus: 'Delta'))
check('render head', true, out.start_with?("accounts: 6\nproducts: 4\ndistinct ownership pairs: 12 (repeated pairs counted once: 1)\naccounts owning every product: 1\n"))
check('render pair line', true, out.include?("  owns Alpha, not Delta: 3 accounts\n"))
check('render singular', true, out.include?("  owns Beta, not Alpha: 1 account\n"))
check('render focus', true, out.include?("focus Delta: 4 accounts own another product but not Delta\n  Account 2: Alpha, Beta\n"))

# Focus list is capped at 20 and says so.
big = "account,product\n" + (1..25).map { |i| "Acc #{format('%02d', i)},A\n" }.join + "Acc 99,B\n"
bf = W.analyze(W.from_csv(big), focus: 'B')[:focus]
check('focus cap total', 25, bf[:total])
check('focus cap shown', 20, bf[:list].size)
check('focus cap text', true, W.render(W.analyze(W.from_csv(big), focus: 'B')).include?('(showing 20)'))

# An account owning nothing cannot exist (every row names a product); one product and one account is fine.
one = W.analyze(W.from_csv("account,product\nx,y\n"))
check('single', [1, 1, 1, 100.0, 0], [one[:accounts], one[:products], one[:own_every], one[:per_product][0][:share], one[:pairs_total]])

# Labels are trimmed and compared ignoring case; header spacing and BOM tolerated.
h = W.from_csv("﻿ Account , PRODUCT \n Acme X ,  Tool \nacme x,tool\nACME X,Other\n")
check('normalised', [1, 2, 3, 1], [h[:accounts].size, h[:products].size, h[:rows], h[:merged]])
check('first spelling', ['Acme X'], h[:accounts].values)

# Arguments.
check('parse path', ['f.csv', nil], W.parse_args(['f.csv']))
check('parse focus', ['f.csv', 'Delta'], W.parse_args(['f.csv', '--focus', 'Delta']))
raises('no file', /no CSV file/) { W.parse_args(['--focus', 'x']) }
raises('unknown option', /unknown option --nope/) { W.parse_args(['f.csv', '--nope']) }
raises('focus needs product', /--focus needs a product/) { W.parse_args(['f.csv', '--focus']) }
raises('two files', /unexpected extra argument/) { W.parse_args(%w[a.csv b.csv]) }

# Input errors.
raises('missing column', /missing column\(s\): product/) { W.from_csv("account,x\na,b\n") }
raises('no rows', /no rows/) { W.from_csv("account,product\n") }
raises('empty account', /row 3: empty account/) { W.from_csv("account,product\na,b\n ,c\n") }
raises('empty product', /row 2: empty product/) { W.from_csv("account,product\na, \n") }

# Command line.
o, _e, st = Open3.capture3(BIN, SAMPLE, '--focus', 'delta')
check('cli ok exit', true, st.success?)
check('cli output matches render', W.render(W.analyze(data, focus: 'delta')), o)
_o, e, st = Open3.capture3(BIN, SAMPLE, '--focus', 'omega')
check('cli unknown product exit', false, st.success?)
check('cli unknown product message', true, e.start_with?('error: unknown product "omega"'))
_o, e, st = Open3.capture3(BIN, File.join(ROOT, 'nope.csv'))
check('cli missing file exit', false, st.success?)
check('cli missing file message', true, e.start_with?('error: No such file'))
_o, e, st = Open3.capture3(BIN, SAMPLE, '--nope')
check('cli bad option exit', false, st.success?)
check('cli bad option message', true, e.start_with?('error: unknown option --nope'))
Dir.mktmpdir do |dir|
  bad = File.join(dir, 'bad.csv')
  File.write(bad, "account,product\na,\n")
  _o, e, st = Open3.capture3(BIN, bad)
  check('cli empty product exit', false, st.success?)
  check('cli empty product message', true, e.start_with?('error: row 2: empty product'))
  File.write(bad, "account,x\na,b\n")
  _o, e, st = Open3.capture3(BIN, bad)
  check('cli missing column exit', false, st.success?)
  check('cli missing column message', true, e.start_with?('error: missing column(s): product'))
  File.write(bad, "account,product\n")
  _o, e, st = Open3.capture3(BIN, bad)
  check('cli no rows exit', false, st.success?)
  check('cli no rows message', true, e.start_with?('error: no rows'))
end

puts "#{$count - $failures} of #{$count} checks passed"
exit($failures.zero? ? 0 : 1)
