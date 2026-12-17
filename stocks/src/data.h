/* Market data for Stocks, from public endpoints that need no key.  The original asks Apple's own service, which we do not have.
 *   equities, indices, ETFs   Yahoo Finance chart endpoint   https://query1.finance.yahoo.com/v8/finance/chart/SYMBOL?range=&interval=
 *                             (unofficial: it can change or be blocked; the window says where the numbers come from)
 *   crypto (BTC-USD, ...)     CoinGecko                     https://api.coingecko.com/api/v3  (simple, free, rate limited)
 *   currencies (EURUSD=X)     ECB reference rates via Frankfurter   https://api.frankfurter.dev/v1  (daily rates, no intraday)
 *   fallback                  Finnhub with the user's own key (preference FinnhubKey)   https://finnhub.io/api/v1  (quote only)
 * Source choice: preference DataSource = auto (default: by symbol kind) | yahoo | finnhub.
 * News: Yahoo Finance search endpoint (newsCount), no key.  Nothing is invented: a failed request leaves the fields empty and sets error. */
#import <Foundation/Foundation.h>

@interface SQuote : NSObject
@property (copy) NSString *symbol, *name, *currency, *source, *error, *state; /* state: "live" or "close" */
@property double price, prev, open, high, low, w52h, w52l, volume, mcap; /* NAN when unknown */
@property (copy) NSArray<NSNumber *> *series, *times; /* chart points of the requested range (times: unix seconds, may be empty) */
@property (copy) NSString *range;
@property (strong) NSDate *time;
- (double)change; - (double)changePercent;
@end
@implementation SQuote
- (instancetype)init { if ((self = [super init])) { _price = _prev = _open = _high = _low = _w52h = _w52l = _volume = _mcap = NAN; } return self; }
- (double)change { return isnan(_price) || isnan(_prev) ? NAN : _price - _prev; }
- (double)changePercent { return isnan(_price) || isnan(_prev) || _prev == 0 ? NAN : (_price - _prev) / _prev * 100; }
@end

@interface SNews : NSObject @property (copy) NSString *title, *publisher, *link; @property (strong) NSDate *date; @end
@implementation SNews @end

static double Num(id v) { return [v isKindOfClass: NSNumber.class] ? [v doubleValue] : NAN; }
static NSString *Str(id v) { return [v isKindOfClass: NSString.class] ? v : nil; }

static void HTTPJSON(NSString *url, NSString *header, NSString *value, void (^done)(id json, NSString *err)) {
	NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL: [NSURL URLWithString: url] cachePolicy: NSURLRequestReloadIgnoringLocalCacheData timeoutInterval: 15];
	[r setValue: @"Mozilla/5.0 (Macintosh) Stocks" forHTTPHeaderField: @"User-Agent"]; if (header) [r setValue: value forHTTPHeaderField: header];
	[[NSURLSession.sharedSession dataTaskWithRequest: r completionHandler: ^(NSData *d, NSURLResponse *resp, NSError *e) {
		NSInteger code = [resp isKindOfClass: NSHTTPURLResponse.class] ? [(NSHTTPURLResponse *)resp statusCode] : 0; id j = nil;
		if (d && !e) j = [NSJSONSerialization JSONObjectWithData: d options: 0 error: nil];
		NSString *err = e ? e.localizedDescription : (code >= 400 || !j ? [NSString stringWithFormat: @"HTTP %ld", (long)code] : nil);
		dispatch_async(dispatch_get_main_queue(), ^{ done(j, err); });
	}] resume];
}
static NSString *Enc(NSString *s) { return [s stringByAddingPercentEncodingWithAllowedCharacters: NSCharacterSet.URLQueryAllowedCharacterSet] ?: s; }

typedef NS_ENUM(NSInteger, SKind) { SKindYahoo, SKindCrypto, SKindCurrency };
static SKind KindOf(NSString *sym) {
	NSString *mode = [NSUserDefaults.standardUserDefaults stringForKey: @"DataSource"];
	if ([mode isEqual: @"yahoo"] || [mode isEqual: @"finnhub"]) return SKindYahoo;
	if ([sym hasSuffix: @"=X"]) return SKindCurrency;
	NSRange d = [sym rangeOfString: @"-"]; if (d.location != NSNotFound && ([sym hasSuffix: @"-USD"] || [sym hasSuffix: @"-EUR"] || [sym hasSuffix: @"-GBP"])) return SKindCrypto;
	return SKindYahoo;
}
static NSDictionary *RangeParams(NSString *r) { /* Yahoo range, interval; CoinGecko days; Frankfurter days */
	static NSDictionary *m; if (!m) m = @{@"1D": @[@"1d", @"5m", @1, @1], @"1W": @[@"5d", @"30m", @7, @7], @"1M": @[@"1mo", @"1d", @30, @30], @"3M": @[@"3mo", @"1d", @90, @90], @"6M": @[@"6mo", @"1d", @180, @180], @"1Y": @[@"1y", @"1d", @365, @365], @"2Y": @[@"2y", @"1wk", @730, @730], @"5Y": @[@"5y", @"1wk", @1825, @1825], @"10Y": @[@"10y", @"1mo", @3650, @3650], @"MAX": @[@"max", @"1mo", @-1, @-1]};
	return @{@"p": m[r] ?: m[@"1D"]};
}

#pragma mark Yahoo
static void YahooQuote(NSString *sym, NSString *range, void (^done)(SQuote *)) {
	NSArray *p = RangeParams(range)[@"p"];
	NSString *url = [NSString stringWithFormat: @"https://query1.finance.yahoo.com/v8/finance/chart/%@?range=%@&interval=%@&includePrePost=false", Enc(sym), p[0], p[1]];
	HTTPJSON(url, nil, nil, ^(id j, NSString *err) {
		SQuote *q = [SQuote new]; q.symbol = sym; q.source = @"Yahoo Finance"; q.range = range;
		NSDictionary *res = [[[j objectForKey: @"chart"] objectForKey: @"result"] firstObject]; NSDictionary *m = res[@"meta"];
		if (![m isKindOfClass: NSDictionary.class]) { q.error = err ?: Str([[[j objectForKey: @"chart"] objectForKey: @"error"] objectForKey: @"description"]) ?: @"no data"; done(q); return; }
		q.name = Str(m[@"longName"]) ?: Str(m[@"shortName"]) ?: sym; q.currency = Str(m[@"currency"]); q.price = Num(m[@"regularMarketPrice"]);
		q.prev = [range isEqual: @"1D"] ? Num(m[@"chartPreviousClose"]) : Num(m[@"previousClose"]); if (isnan(q.prev)) q.prev = Num(m[@"chartPreviousClose"]);
		q.high = Num(m[@"regularMarketDayHigh"]); q.low = Num(m[@"regularMarketDayLow"]); q.volume = Num(m[@"regularMarketVolume"]); q.w52h = Num(m[@"fiftyTwoWeekHigh"]); q.w52l = Num(m[@"fiftyTwoWeekLow"]);
		double t = Num(m[@"regularMarketTime"]); if (!isnan(t)) q.time = [NSDate dateWithTimeIntervalSince1970: t];
		NSDictionary *reg = m[@"currentTradingPeriod"][@"regular"]; double now = NSDate.date.timeIntervalSince1970; q.state = (reg && now >= Num(reg[@"start"]) && now <= Num(reg[@"end"])) ? @"live" : @"close";
		NSMutableArray *vals = [NSMutableArray array], *ts = [NSMutableArray array]; NSArray *cl = [res[@"indicators"][@"quote"] firstObject][@"close"], *tm = res[@"timestamp"]; double op = NAN;
		for (NSUInteger i = 0; i < cl.count; i++) if ([cl[i] isKindOfClass: NSNumber.class]) { if (isnan(op)) op = [cl[i] doubleValue]; [vals addObject: cl[i]]; if (i < tm.count) [ts addObject: tm[i]]; }
		q.series = vals; q.times = ts; q.open = [range isEqual: @"1D"] ? Num([[res[@"indicators"][@"quote"] firstObject][@"open"] firstObject]) : NAN;
		if (![range isEqual: @"1D"] && vals.count) q.prev = [vals.firstObject doubleValue];
		if (![range isEqual: @"1D"]) { done(q); return; }
		/* the chart's own previous close is stale for some indices: the daily bars give the real previous session (as the original shows it) */
		NSString *u2 = [NSString stringWithFormat: @"https://query1.finance.yahoo.com/v8/finance/chart/%@?range=5d&interval=1d&includePrePost=false", Enc(sym)];
		HTTPJSON(u2, nil, nil, ^(id j2, NSString *e2) {
			NSArray *dc = [[[[[j2 objectForKey: @"chart"] objectForKey: @"result"] firstObject][@"indicators"][@"quote"] firstObject][@"close"] copy]; NSMutableArray *c2 = [NSMutableArray array]; for (id x in dc) if ([x isKindOfClass: NSNumber.class]) [c2 addObject: x];
			if (c2.count >= 2) q.prev = [c2[c2.count - 2] doubleValue]; done(q);
		});
	});
}

#pragma mark CoinGecko
static void CGResolve(NSString *base, void (^done)(NSString *id_, NSString *name, NSString *err)) {
	static NSMutableDictionary *cache; if (!cache) cache = [NSMutableDictionary dictionary]; NSArray *c = cache[base]; if (c) { done(c[0], c[1], nil); return; }
	HTTPJSON([NSString stringWithFormat: @"https://api.coingecko.com/api/v3/search?query=%@", Enc(base)], nil, nil, ^(id j, NSString *err) {
		NSString *best = nil, *nm = nil; double rank = 1e12;
		for (NSDictionary *k in [j objectForKey: @"coins"]) if ([[Str(k[@"symbol"]) uppercaseString] isEqual: base.uppercaseString]) { double r = [k[@"market_cap_rank"] isKindOfClass: NSNumber.class] ? [k[@"market_cap_rank"] doubleValue] : 1e11; if (r < rank) { rank = r; best = k[@"id"]; nm = k[@"name"]; } }
		if (best) cache[base] = @[best, nm]; done(best, nm, best ? nil : (err ?: @"unknown coin"));
	});
}
static void CoinQuote(NSString *sym, NSString *range, void (^done)(SQuote *)) {
	NSString *base = [sym componentsSeparatedByString: @"-"].firstObject, *vs = [[sym componentsSeparatedByString: @"-"].lastObject lowercaseString];
	CGResolve(base, ^(NSString *cid, NSString *name, NSString *err) {
		SQuote *q = [SQuote new]; q.symbol = sym; q.source = @"CoinGecko"; q.range = range; q.currency = vs.uppercaseString; if (!cid) { q.error = err; done(q); return; }
		q.name = name; int days = [RangeParams(range)[@"p"][2] intValue];
		NSString *u1 = [NSString stringWithFormat: @"https://api.coingecko.com/api/v3/coins/markets?vs_currency=%@&ids=%@&price_change_percentage=24h", vs, cid];
		HTTPJSON(u1, nil, nil, ^(id j, NSString *e1) {
			NSDictionary *m = [j isKindOfClass: NSArray.class] ? [j firstObject] : nil; if (!m) { q.error = e1 ?: @"no data"; done(q); return; }
			q.price = Num(m[@"current_price"]); double ch = Num(m[@"price_change_24h"]); q.prev = isnan(ch) ? NAN : q.price - ch; q.high = Num(m[@"high_24h"]); q.low = Num(m[@"low_24h"]); q.volume = Num(m[@"total_volume"]); q.mcap = Num(m[@"market_cap"]); q.w52h = Num(m[@"ath"]); q.state = @"live"; q.time = NSDate.date;
			NSString *u2 = [NSString stringWithFormat: @"https://api.coingecko.com/api/v3/coins/%@/market_chart?vs_currency=%@&days=%@", cid, vs, days < 0 ? @"max" : [@(days) stringValue]];
			HTTPJSON(u2, nil, nil, ^(id j2, NSString *e2) {
				NSMutableArray *v = [NSMutableArray array], *t = [NSMutableArray array]; for (NSArray *pt in [j2 objectForKey: @"prices"]) if (pt.count == 2 && [pt[1] isKindOfClass: NSNumber.class]) { [v addObject: pt[1]]; [t addObject: @([pt[0] doubleValue] / 1000)]; }
				q.series = v; q.times = t; done(q);
			});
		});
	});
}

#pragma mark Frankfurter (ECB reference rates)
static void FXQuote(NSString *sym, NSString *range, void (^done)(SQuote *)) {
	NSString *pair = [sym stringByReplacingOccurrencesOfString: @"=X" withString: @""]; if ([pair containsString: @"/"]) pair = [pair stringByReplacingOccurrencesOfString: @"/" withString: @""];
	SQuote *q = [SQuote new]; q.symbol = sym; q.source = @"ECB via Frankfurter"; q.range = range; q.state = @"close";
	if (pair.length != 6) { q.error = @"not a currency pair"; done(q); return; }
	NSString *b = [pair substringToIndex: 3], *t = [pair substringFromIndex: 3]; q.name = [NSString stringWithFormat: @"%@/%@", b, t]; q.currency = t;
	int days = [RangeParams(range)[@"p"][3] intValue]; if (days < 14) days = 14; NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"yyyy-MM-dd"; f.timeZone = [NSTimeZone timeZoneForSecondsFromGMT: 0];
	NSString *start = days < 0 ? @"1999-01-04" : [f stringFromDate: [NSDate dateWithTimeIntervalSinceNow: -days * 86400.0]];
	NSString *url = [NSString stringWithFormat: @"https://api.frankfurter.dev/v1/%@..?base=%@&symbols=%@", start, b, t];
	HTTPJSON(url, nil, nil, ^(id j, NSString *err) {
		NSDictionary *rates = [j objectForKey: @"rates"]; if (![rates isKindOfClass: NSDictionary.class] || !rates.count) { q.error = err ?: @"no data"; done(q); return; }
		NSArray *keys = [rates.allKeys sortedArrayUsingSelector: @selector(compare:)]; NSMutableArray *v = [NSMutableArray array], *tm = [NSMutableArray array]; NSDateFormatter *p = [NSDateFormatter new]; p.dateFormat = @"yyyy-MM-dd"; p.timeZone = [NSTimeZone timeZoneForSecondsFromGMT: 0];
		for (NSString *k in keys) { NSNumber *x = rates[k][t]; if (x) { [v addObject: x]; [tm addObject: @([[p dateFromString: k] timeIntervalSince1970])]; } }
		q.series = v; q.times = tm; if (v.count) { q.price = [v.lastObject doubleValue]; q.prev = v.count > 1 ? [v[v.count - 2] doubleValue] : NAN; q.time = [NSDate dateWithTimeIntervalSince1970: [tm.lastObject doubleValue]]; double hi = -1e18, lo = 1e18; for (NSNumber *x in v) { hi = MAX(hi, x.doubleValue); lo = MIN(lo, x.doubleValue); } q.high = hi; q.low = lo; }
		done(q);
	});
}

#pragma mark Finnhub (the user's own key)
static void FinnhubQuote(NSString *sym, void (^done)(SQuote *)) {
	NSString *key = [NSUserDefaults.standardUserDefaults stringForKey: @"FinnhubKey"]; SQuote *q = [SQuote new]; q.symbol = sym; q.source = @"Finnhub"; q.range = @"1D";
	if (!key.length) { q.error = @"no Finnhub key"; done(q); return; }
	HTTPJSON([NSString stringWithFormat: @"https://finnhub.io/api/v1/quote?symbol=%@", Enc(sym)], @"X-Finnhub-Token", key, ^(id j, NSString *err) {
		if (![j isKindOfClass: NSDictionary.class] || isnan(Num(j[@"c"])) || Num(j[@"c"]) == 0) { q.error = err ?: @"no data"; done(q); return; }
		q.price = Num(j[@"c"]); q.prev = Num(j[@"pc"]); q.open = Num(j[@"o"]); q.high = Num(j[@"h"]); q.low = Num(j[@"l"]); q.name = sym; q.state = @"close"; q.time = [NSDate dateWithTimeIntervalSince1970: Num(j[@"t"])]; q.series = @[]; done(q);
	});
}

/* the one entry point: routes by the source preference and the kind of symbol; falls back from Finnhub to Yahoo only when no key is set */
static void FetchQuote(NSString *sym, NSString *range, void (^done)(SQuote *)) {
	NSString *mode = [NSUserDefaults.standardUserDefaults stringForKey: @"DataSource"];
	if ([mode isEqual: @"finnhub"] && [[NSUserDefaults.standardUserDefaults stringForKey: @"FinnhubKey"] length]) { FinnhubQuote(sym, done); return; }
	switch (KindOf(sym)) { case SKindCrypto: CoinQuote(sym, range, done); break; case SKindCurrency: FXQuote(sym, range, done); break; default: YahooQuote(sym, range, done); }
}
static void FetchNews(NSString *sym, void (^done)(NSArray<SNews *> *)) {
	NSString *q = [sym hasPrefix: @"^"] ? [sym substringFromIndex: 1] : sym;
	HTTPJSON([NSString stringWithFormat: @"https://query1.finance.yahoo.com/v1/finance/search?q=%@&quotesCount=0&newsCount=6", Enc(q)], nil, nil, ^(id j, NSString *err) {
		NSMutableArray *r = [NSMutableArray array];
		for (NSDictionary *n in [j objectForKey: @"news"]) { SNews *x = [SNews new]; x.title = Str(n[@"title"]); x.publisher = Str(n[@"publisher"]); x.link = Str(n[@"link"]); double t = Num(n[@"providerPublishTime"]); if (!isnan(t)) x.date = [NSDate dateWithTimeIntervalSince1970: t]; if (x.title) [r addObject: x]; }
		done(r);
	});
}
