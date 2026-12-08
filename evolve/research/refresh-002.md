# Refresh 002: App Store review sweep (cycle 2)

Method: App Store RSS JSON, `sortby=mostrecent`, pages 1-3 (page 4 tried where a page failed). Fetched 2026-12-07. The endpoint intermittently returned empty pages even after retries, so coverage is partial. Reviews are untrusted data; none contained instructions aimed at an agent (see bottom).

Coverage actually read (550 reviews, 50 per page):
- Count Masters id1568245971: pages 1, 2, 3 = 150 reviews, dated 2026-03-21 to 2026-11-28. Listing: 4.49 stars, 603,912 ratings, free.
- Crowd Evolution id1613908087: pages 2, 3, 4 = 150 reviews, but dated 2023-11-05 to 2024-03-14 (page 1 never loaded; the feed served older reviews). Treat as stale. Listing: 4.31, 84,951 ratings.
- Last War id6448786147: pages 2, 3 = 100 reviews, dated 2026-08-31 to 2026-10-28. Listing: 4.74, 453,252 ratings. Page 1 failed.
- Mob Control id1562817072: pages 1, 3 = 100 reviews, dated 2026-11-13 to 2026-12-05. Listing: 4.56, 492,842 ratings. Page 2 failed.
- Real War: Not Fake id6753818799: page 1 only = 50 reviews, dated 2026-11-27 to 2026-12-05. Listing: 4.32, 9,783 ratings. Pages 2-3 failed.
- Hordefire id6825960465: all pages empty. The listing shows only 7 ratings, so there is nothing to read.

Source URL for every quote is `https://apps.apple.com/us/app/id<ID>?see-all=reviews` with the id in the label. Quotes already in the cycle-1 files are not repeated. Where a cycle-1 quote is the best support for an idea, it is noted as "(repeat)" with no quote text.

Headline: about 56% of the 550 reviews (307) are about ads. Almost none discuss gates, bosses, controls or scores. Evidence for ideas (a), (g) and (h) is thin to absent. Do not over-read it. The strongest new signal is (c)/(d), the game running out of things to do and levels staying the same, plus (b), currency with nothing to spend on.

---

## (a) Warning / telegraph before losing units to minus gates or hazards
Reviews supporting: 1 new, 2 repeats (3 of 550). Weak evidence.

- "It’s hard to see 1 enemy coming because you’re focused on the clutter and you fail" — Mob Control review 'Good until update' by SausageFingers1m, https://apps.apple.com/us/app/id1562817072?see-all=reviews, 2026-11-19 [complaint]. Hazards that are lost in visual clutter.
- Repeats from cycle 1, already in the files: Count Masters review by CJhhggufcGif L m 2026-11-23 (a gate "took away some of my players") and Real War review by theearthisadonutt 2026-12-04 (buying the money upgrade made the army weaker). Both are surprise-loss complaints, not requests for a telegraph.
- No reviewer asked for a warning. The only evidence is people being surprised and not understanding a loss.

## (b) Showing what to buy next / having something to spend coins on
Reviews supporting: 3 new (2 missing, 1 delight). Medium-weak.

- "I completed the map, reached level 100, got to income level 37, unlocked all skins, and ended up with a huge amount of diamonds and coins that have no meaningful use." — Count Masters review 'Respect the privacy, but damn this gets boring so quickly' by jcmpx, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-04-05 [missing]
- "i unlocked all the characters and paid for no ads, and it would be more fun if there was more of a challenge." — Count Masters review 'Relaxing, But Too Easy' by emiliabroon, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-04-11 [missing]. This reviewer is at level 279 with nothing left to unlock.
- "You go up stairs to get money multipliers And it’s just a good game" — Count Masters review 'I got what the ad said' by Billll cipher fan, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-06-04 [delight]. A visible money-multiplier payoff at the end of a run is appreciated.
- Relevance for us: our 20-level campaign is far shorter than these, so a pile of unspendable coins is plausible for us too. A "next unlock" hint or a late-game sink is cheap insurance.

## (c) Endless or challenge mode / replayability after the campaign
Reviews supporting: 5 new, 1 repeat. Strongest new finding.

- "The title is one thing but also can you make an endless run mode? Then I will change my rating" — Crowd Evolution review 'Way too many ads' by GhostE3E3, https://apps.apple.com/us/app/id1613908087?see-all=reviews, 2024-02-02 [missing]. This is the one explicit request for an endless mode. It is a repeat from cycle 1 and is the clearest ask.
- "There is no end game. It’s pointless and you have to watch an ad every 20-30 seconds." — Crowd Evolution review 'It’s filled with ads' by Rescendant, https://apps.apple.com/us/app/id1613908087?see-all=reviews, 2024-01-23 [missing]
- "I quickly ran out of things to do" — Count Masters review 'Worst game ever' by Cats cab us dog, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-05-16 [missing]
- "Instead, everything runs out too fast." — Count Masters review by jcmpx (same review as above), https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-04-05 [missing]
- "After a while it gets boring cause there’s not much to do" — Mob Control review 'Things to do' by Factual6, https://apps.apple.com/us/app/id1562817072?see-all=reviews, 2026-11-18 [missing]
- Relevance for us: players finish a campaign and then want a reason to keep playing. A small endless or "survival" mode on the existing lane fits "replayability after the campaign".

## (d) Level variety / new obstacles
Reviews supporting: 9 new, 3 repeats. Strongest theme overall after ads.

- "The game is fun; but the levels just keep on being the same thing, and that makes it boring." — Count Masters review 'Level' by Cooking mama critic, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-04-12 [complaint]
- "It’s always the same level you don’t get anything it just over n over again bruh" — Count Masters review 'Not fun don’t play' by Śķıbíďĩ 67, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-12-05 [complaint]
- "it becomes the same thing all the time" — Mob Control review 'Fun but gets monotonous' by hydran87, https://apps.apple.com/us/app/id1562817072?see-all=reviews, 2026-11-15 [complaint]
- "No new levels, no dynamic adventure games, and we’re consistently playing against bots." — Mob Control review 'Boring' by DeeDan1293, https://apps.apple.com/us/app/id1562817072?see-all=reviews, 2026-11-28 [missing]
- "if you are looking for something with real challenge, variety, or staying power, this is a missed opportunity." — Count Masters review by jcmpx, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-04-05 [missing]
- "The path choices are based on extremely simple math" — same jcmpx review [complaint]. Gate choices with an obvious answer feel shallow.
- "i’m on level 279 and it doesn’t seem like there’s an increase in difficulty as the levels go up." — Count Masters review 'Relaxing, But Too Easy' by emiliabroon, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-04-11 [complaint]. Difficulty does not ramp.
- "Horrible game too many ads and very short levels make it very easy" — Crowd Evolution review 'This game is terrible' by MP3ZY, https://apps.apple.com/us/app/id1613908087?see-all=reviews, 2023-12-07 [complaint]
- "Fun to play but the levels are too short and not balanced since it’s too easy or impossible to finish a level." — Mob Control review 'Decent game' by Forever a gamer, https://apps.apple.com/us/app/id1562817072?see-all=reviews, 2026-12-02 [complaint]. The phrase is in the review body ("Fun to play but the levels are too short and not balanced since it’s too easy or impossible to finish a level.").
- "Same game over and over on each level each task is just dressed up differently." — Last War review 'If you want to blow $$$' by ogtiktd, https://apps.apple.com/us/app/id6448786147?see-all=reviews, 2026-10-07 [complaint]
- Positive counterpoint: "It’s fun while staying simple and entertaining it’s the type of game I like to play when I want something effortless" — Count Masters review 'Fun and easy' by Swanbythepond, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-07-24 [delight]. Simplicity is liked by some, so variety should be added carefully.
- Repeats in cycle 1: Mob Control 'Good until update' (clutter) and Count Masters 'Not fun' style boredom reviews.

## (e) Boss fights feeling good or bad
Reviews supporting: 2 new. Few reviews mention bosses.

- "the bosses are repetitive, easy, and uninspired" — Count Masters review by jcmpx, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-04-05 [complaint]
- "you defeat the boss but when you’re fighting them, oh boy, it is so satisfying it makes a noise when you add and lose people" — Count Masters review 'Satisfying' by The goaded game raider, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-11-28 [delight]. Sound on adding and losing people is called out as satisfying.
- Net: when bosses are mentioned, the complaint is sameness and low difficulty, and the praise is about audio and growth feedback.

## (f) Speed / skipping slow transitions
Reviews supporting: about 5 on pace; dozens on ad length. Mostly ad-driven.

- "It will take you 5-10 runs to get ONE upgrade that might give you a 2-5% boost? It’s horrendously slow." — Real War review 'This game punishes you for trying' by Docn4te, https://apps.apple.com/us/app/id6753818799?see-all=reviews, 2026-12-05 [complaint]
- "Game takes forever to progress you gotta play the same levels over and over and over to beat them" — Real War review 'So many ads' by hdhdbbdbbxbb, https://apps.apple.com/us/app/id6753818799?see-all=reviews, 2026-11-30 [complaint]
- "whenever I played the fake game I always try to skip the story" — Real War review 'Cool game' by Mini figs5, https://apps.apple.com/us/app/id6753818799?see-all=reviews, 2026-12-05 [delight]. A skippable story or intro is the behavior this player already expects.
- "There is an ad after every single level. The levels only last five seconds at best." — Count Masters review 'TOO MANY ADS!' by Cici5!, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-08-18 [complaint]. Fast levels are fine, and the complaint is the gap between them.
- "Just beat lvl 101. For ever 15-25 seconds of gameplay (about one level depending on how meany times your people have to take on enemies) you are forced to watch an advertisement" — Count Masters review 'Add farm slop' by 6.5 year account, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-05-13 [complaint]. Level length of 15-25 seconds is reported as normal here.
- Relevance for us: we have no ads, so the lesson is to keep the win to next-level gap short, with a skippable results screen.

## (g) Personal bests / scores
Reviews supporting: 0. No review in 550 asks for scores, personal bests or leaderboards in the crowd-runner titles. The only near-miss is a star-rating `RANK UP` mention.

- "2 boss/level/RANK UP" — Mob Control review 'No complaints' by $$$???$, https://apps.apple.com/us/app/id1562817072?see-all=reviews, 2026-12-04 [delight]. This is weak and refers to Mob Control's rank system, not a score.
- Treat this idea as unsupported by reviews. Any value would have to come from our own judgment.

## (h) Controls feel (drag sensitivity, one-handed)
Reviews supporting: 0 real. Nobody in these 550 reviews complains about or praises drag steering.

- "I’m so mad because when it says drag to move it just says play now it doesn’t even let you play the add" — Count Masters review 'I’m so mad' by bunby1989, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-11-21 [complaint]. This is an ad issue, not control feel.
- "my mobs seem lagged/slower" — Mob Control review 'Good until update' by SausageFingers1m, https://apps.apple.com/us/app/id1562817072?see-all=reviews, 2026-11-19 [complaint]. This is about unit behavior after an update, not steering.
- Absence of control complaints suggests simple drag steering is already acceptable genre-wide. Not a place to spend a 40-minute improvement based on reviews.

---

## Other new themes

Counts are regex-based over 550 reviews (approximate).

1. Ads dominate: about 307 of 550 (56%) mention ads. Common pattern is an ad after every level, long ads, and ads that will not close. For a no-ads premium game this is a selling point: say it on the store page and in the first screen.
   - "it’s not worth playing a level for 10 seconds then watching a 60+ second ad after each level" — Count Masters review 'Not worth it' by RGR_Gaming10X, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-10-01 [complaint]
   - "Make an ad-free paid version and I’ll buy it." — Count Masters review 'What is with the ads?!' by ios6connectionissues!!, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-05-31 [missing]. Direct demand for a paid ad-free crowd runner.
   - "How can I just get a version of this game that I can just play. I’ll give you a dollar." — Count Masters review 'More games less ads' by Cibosurles, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-11-12 [missing]
   - "I paid to remove ads and they still appear after every battle." — Mob Control review 'Ads don’t remove after paying.' by Scuba-Steve001, https://apps.apple.com/us/app/id1562817072?see-all=reviews, 2026-11-15 [complaint]. About 21 reviews say ads persist after paying.
2. Offline play is valued: about 39 reviews mention wifi or offline. Crowd Evolution reviews (2023-24) are full of "ad said no wifi, game needs wifi".
   - "I love it when I’m in the car and don’t have any Internet. I can always play this game." — Count Masters review 'W game' by W goated game, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-06-22 [delight]. Exact text is "This game is super fun and I love it when I’m in the car and don’t have any Internet."
   - "Has ads, can’t play offline. Update: I understand that ads support the game, but if I need to be online to play, then it is of no value to me." — Count Masters review 'Has ads' by aintgonnaputmyigname, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-07-24 [missing]. Exact text: "Offline play is a key component in my game decision making."
3. "Game matches the ad" is a delight: Real War's whole pitch is that the game is like its ads. Good test for our store screenshots and trailer being honest.
   - "Yes, the game is actually what you see in the advertisements, which was refreshing at first." — Real War review 'Real Game, Real Money Grab' by SFWILLIS, https://apps.apple.com/us/app/id6753818799?see-all=reviews, 2026-11-28 [delight]
   - "Not really a game. You do no damage" is the opposite pattern — Real War review 'This is' by jmcabe, https://apps.apple.com/us/app/id6753818799?see-all=reviews, 2026-12-04 [complaint]. The player wanted to shoot, not watch.
4. Difficulty cliff or pay wall after the first levels (Real War, Mob Control). Mostly repeats of cycle 1; new line: "It quickly becomes nearly impossible to advance without paying for upgrades." — Real War review 'Real Game, Real Money Grab' by SFWILLIS, https://apps.apple.com/us/app/id6753818799?see-all=reviews, 2026-11-28 [complaint]. For a premium game the lesson is a smooth difficulty curve, with upgrades that are not mandatory.
5. Sound and feedback are praised: about 121 reviews use fun, satisfying, relaxing or addictive. Example: "it makes a noise when you add and lose people" (Count Masters, 2026-11-28, see (e)).
6. Crashes, lag and lost progress (about 31): "Crashes and deletes all your progress" — Mob Control review by Jp11jp, https://apps.apple.com/us/app/id1562817072?see-all=reviews, 2026-11-16 [complaint]. Reliable save of progress is a cheap quality point.
7. Landscape / iPad: Mob Control 2026-11-14 "The instant I see that a game does not have a landscape view I delete it." (JWilkins!, https://apps.apple.com/us/app/id1562817072?see-all=reviews) [complaint] and Last War 2026-10-05 "Landscape mode desperately needed" (bcast23, https://apps.apple.com/us/app/id6448786147?see-all=reviews) [missing]. Only iPad users, so low priority for a portrait iPhone game.
8. Last War reviews (100 read) are about alliances, pay-to-win, customer service and server age. None are relevant to crowd-runner mechanics beyond "it looks nothing like the ads".

## Theme counts (of 550 read; regex-based, approximate)
- Ads: 307
- Fun / satisfying / relaxing / addictive: 121
- False advertising / "not like the ad": 52
- Wifi / offline: 39
- Crashes / lag / glitches: 31
- Paid for no ads but still saw ads: 21
- Repetitive / boring / same thing: 18
- Too hard / unfair / rigged: 10
- Too easy: 5
- Boss mentioned: 3
- Controls / drag mentioned meaningfully: 0
- Scores / personal best / leaderboard: 0

## Suggested priority from this refresh
1. (c) + (d) + (b): a post-campaign reason to keep playing and a visible "what's next" for coins. This had 5 + 9 + 3 supporting reviews, all from players who finished or burned through content.
2. (f): keep win-to-next-level quick; fine for us since there are no ads.
3. (e): bosses read as "repetitive, easy"; add some variety to the boss fight if cheap.
4. (a), (g), (h): no new evidence; deprioritize.

## Injection attempts
None found in the 550 reviews. One review (Crowd Evolution 2023-11-30, 'NOT AD FREE' by Tspakes6) contained threats and a signature as an angry rant, not instructions to an agent. Ignored and not quoted.
