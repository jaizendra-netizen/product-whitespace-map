# product-whitespace-map

Ruby command line tool and library. Give it a CSV of the account and product pairs in your own list. It counts the owners of each product, shows the share of accounts that own it and how many do not, lists the "owns Q, not P" pairs, and ranks the accounts missing the most products. With --focus it lists the accounts that own something else but not one product you name.

Part of the [OneGTMLab](https://www.onegtmlab.dev) free GTM tools. Background on the idea: [Salesforce](https://www.onegtmlab.dev/tool-directory/crm/salesforce).

## Install

```
gem install product-whitespace-map
```

## Use

CSV columns: account, product. Both are labels from your own list. They are trimmed and compared ignoring upper and lower case, and the first spelling seen is shown. The same account and product pair listed twice counts once, and the number of repeated pairs is printed. Products are sorted by owners, highest first, then by name. The "owns Q, not P" section takes every ordered pair of different products with at least one account owning Q but not P, and shows the top 10 by number of accounts, then by names (the total number of such pairs is printed). The accounts missing the most products are sorted by missing count, highest first, then by account name, and show how many products they own; the top 10 are shown. Option --focus PRODUCT (any case) lists up to 20 accounts, sorted by account name, that own at least one other product but not PRODUCT, with what they own; a product that is not in the file is an error that lists the products found. Percentages are rounded half up to 1 decimal. Whitespace here is only a gap in your own list: it says nothing about whether an account is a fit for a product, and the tool knows no product catalogue and reads no vendor data. A missing file, a missing column, an empty account or product (the row is named), an unknown option or a CSV with no rows stops the run with an error and a non-zero exit code.

```
$ ruby bin/product-whitespace-map sample.csv --focus Delta
accounts: 6
products: 4
distinct ownership pairs: 12 (repeated pairs counted once: 1)
accounts owning every product: 1

product owners    share without it
Alpha        4    66.7%          2
Beta         3    50.0%          3
Gamma        3    50.0%          3
Delta        2    33.3%          4

owns Q but not P (top 10 of 11)
  owns Alpha, not Delta: 3 accounts
  owns Alpha, not Beta: 2 accounts
  owns Alpha, not Gamma: 2 accounts
  owns Beta, not Delta: 2 accounts
  owns Beta, not Gamma: 2 accounts
  owns Gamma, not Beta: 2 accounts
  owns Beta, not Alpha: 1 account
  owns Delta, not Alpha: 1 account
  owns Delta, not Beta: 1 account
  owns Gamma, not Alpha: 1 account

accounts missing the most products (top 10 of 6)
  Account 4 missing 3, owns 1
  Account 5 missing 3, owns 1
  Account 2 missing 2, owns 2
  Account 3 missing 2, owns 2
  Account 6 missing 2, owns 2
  Account 1 missing 0, owns 4

focus Delta: 4 accounts own another product but not Delta
  Account 2: Alpha, Beta
  Account 3: Alpha, Gamma
  Account 4: Beta
  Account 5: Alpha
```

## Test

```
ruby test/run.rb
```

Offline, no network calls, no dependencies beyond the language runtime. MIT licensed.
