# frozen_string_literal: true

require 'csv'
require 'set'

# Show which products each account in YOUR list owns and where the gaps are.
# A gap is only a hole in your own list: it says nothing about whether the account is a fit.
module ProductWhitespaceMap
  # Percentage of n in d, rounded half up to 1 decimal. 0.0 when d is 0.
  def self.pct(n, d)
    return 0.0 if d.zero?

    Rational(n * 100, d).round(1).to_f
  end

  def self.sort_key(label)
    [label.downcase, label]
  end

  # Returns { accounts: {key => label}, products: {key => label}, owns: {account_key => Set[product_key]}, rows:, merged: }.
  # Labels are trimmed and compared ignoring case; the first spelling seen is shown. The same pair twice counts once.
  def self.from_csv(text)
    table = CSV.parse(text.sub(/\A﻿/, ''), headers: true, header_converters: ->(h) { h.to_s.strip.downcase })
    missing = %w[account product] - table.headers.compact
    raise ArgumentError, "missing column(s): #{missing.join(', ')}" unless missing.empty?
    raise ArgumentError, 'no rows in the CSV' if table.empty?

    accounts = {}
    products = {}
    owns = {}
    merged = 0
    table.each_with_index do |r, i|
      line = i + 2
      account = r['account'].to_s.strip
      product = r['product'].to_s.strip
      raise ArgumentError, "row #{line}: empty account" if account.empty?
      raise ArgumentError, "row #{line}: empty product" if product.empty?

      ak = account.downcase
      pk = product.downcase
      accounts[ak] ||= account
      products[pk] ||= product
      set = (owns[ak] ||= Set.new)
      merged += 1 if set.include?(pk)
      set << pk
    end
    { accounts: accounts, products: products, owns: owns, rows: table.size, merged: merged }
  end

  # focus: product label (any case) or nil. Raises ArgumentError for an unknown product.
  def self.analyze(data, focus: nil)
    accounts = data[:accounts]
    products = data[:products]
    owns = data[:owns]
    n_acc = accounts.size
    n_prod = products.size

    per_product = products.map do |pk, label|
      owners = owns.count { |_a, set| set.include?(pk) }
      { label: label, owners: owners, share: pct(owners, n_acc), without: n_acc - owners }
    end
    per_product.sort_by! { |p| [-p[:owners], *sort_key(p[:label])] }

    pairs = []
    products.each do |qk, qlabel|
      products.each do |pk, plabel|
        next if qk == pk

        n = owns.count { |_a, set| set.include?(qk) && !set.include?(pk) }
        pairs << { owns: qlabel, not: plabel, accounts: n } if n.positive?
      end
    end
    pairs.sort_by! { |x| [-x[:accounts], *sort_key(x[:owns]), *sort_key(x[:not])] }

    missing = accounts.map do |ak, label|
      { account: label, owned: owns[ak].size, missing: n_prod - owns[ak].size }
    end
    missing.sort_by! { |m| [-m[:missing], *sort_key(m[:account])] }

    result = {
      accounts: n_acc, products: n_prod, rows: data[:rows], merged: data[:merged],
      pairs_distinct: owns.values.sum(&:size),
      own_every: owns.count { |_a, set| set.size == n_prod },
      per_product: per_product, pairs_total: pairs.size, pairs: pairs.first(10),
      missing_total: missing.size, missing: missing.first(10)
    }
    if focus
      fk = focus.downcase
      raise ArgumentError, "unknown product #{focus.inspect}, products in the file: #{products.values.sort_by { |l| sort_key(l) }.join(', ')}" unless products.key?(fk)

      list = accounts.filter_map do |ak, label|
        set = owns[ak]
        next if set.include?(fk) || set.empty?

        { account: label, owns: set.map { |k| products[k] }.sort_by { |l| sort_key(l) } }
      end
      list.sort_by! { |x| sort_key(x[:account]) }
      result[:focus] = { product: products[fk], total: list.size, list: list.first(20) }
    end
    result
  end

  def self.render(r)
    out = +"accounts: #{r[:accounts]}\nproducts: #{r[:products]}\n"
    out << "distinct ownership pairs: #{r[:pairs_distinct]} (repeated pairs counted once: #{r[:merged]})\n"
    out << "accounts owning every product: #{r[:own_every]}\n\n"
    w = [r[:per_product].map { |p| p[:label].length }.max, 7].max
    out << format("%-#{w}s %6s %8s %10s\n", 'product', 'owners', 'share', 'without it')
    r[:per_product].each do |p|
      out << format("%-#{w}s %6d %7.1f%% %10d\n", p[:label], p[:owners], p[:share], p[:without])
    end
    out << "\nowns Q but not P (top 10 of #{r[:pairs_total]})\n"
    r[:pairs].each do |x|
      out << "  owns #{x[:owns]}, not #{x[:not]}: #{x[:accounts]} #{x[:accounts] == 1 ? 'account' : 'accounts'}\n"
    end
    out << "\naccounts missing the most products (top 10 of #{r[:missing_total]})\n"
    aw = r[:missing].map { |m| m[:account].length }.max
    r[:missing].each do |m|
      out << format("  %-#{aw}s missing %d, owns %d\n", m[:account], m[:missing], m[:owned])
    end
    if (f = r[:focus])
      out << "\nfocus #{f[:product]}: #{f[:total]} #{f[:total] == 1 ? 'account owns' : 'accounts own'} another product but not #{f[:product]}"
      out << " (showing #{f[:list].size})" if f[:total] > f[:list].size
      out << "\n"
      f[:list].each { |x| out << "  #{x[:account]}: #{x[:owns].join(', ')}\n" }
    end
    out
  end

  # Returns [path, focus]; raises ArgumentError on bad input.
  def self.parse_args(argv)
    args = argv.dup
    path = nil
    focus = nil
    until args.empty?
      arg = args.shift
      case arg
      when '--focus'
        raise ArgumentError, '--focus needs a product' if args.empty?

        focus = args.shift.to_s.strip
        raise ArgumentError, '--focus needs a non-empty product' if focus.empty?
      when /\A-/ then raise ArgumentError, "unknown option #{arg}"
      else
        raise ArgumentError, "unexpected extra argument #{arg.inspect}" if path

        path = arg
      end
    end
    raise ArgumentError, 'no CSV file given' unless path

    [path, focus]
  end
end
