//! The store cases of apps/server/test/api.test.ts, "store: the leader per problem" and "caps the ids of one
//! store lookup" ("a database of an older version" is shown through the routes in native/server/http-tests/api.test.ts).

use super::*;

fn pending_or(p: f64, score: f64, verification: &str) -> NewSubmission {
    let mut e = entry(4.0, 4.0, p, score, &format!("P{p}"));
    e.pieces = Vec::new();
    e.created_at = "2026-10-12T00:00:00.000Z".to_string();
    e.found_with = Some("hand".to_string());
    e.verification = verification.to_string();
    e
}

// api.test.ts: "applies the tie rule to every P, with and without pending entries"
#[test]
fn applies_the_tie_rule_to_every_p_with_and_without_pending_entries() {
    let store = open(":memory:");
    let add = |p: f64, score: f64, verification: &str| store.insert(&pending_or(p, score, verification)).unwrap();
    // P = 2: equal scores
    let id2a = add(2.0, 2.0, "none");
    add(2.0, 2.0, "none");
    // P = 3: the later one is smaller by less than the tolerance
    let id3a = add(3.0, 3.0, "none");
    add(3.0, 3.0 * (1.0 - SCORE_TIE / 2.0), "none");
    // P = 4: two equal claims awaiting review ahead of an ordinary entry
    let id4a = add(4.0, 4.0, "none");
    let id4b = add(4.0, 3.9, "pending");
    add(4.0, 3.9, "pending");
    // P = 5: nothing but a claim
    let id5a = add(5.0, 5.0, "pending");
    // P = 6: a rejected entry is never the minimum that the others are measured against
    let id6a = add(6.0, 6.0, "none");
    add(6.0, 5.0, "rejected");
    add(6.0, 6.0, "none");
    // P = 7: a real improvement, and a confirmed entry counts as reviewed
    add(7.0, 7.0, "none");
    let id7b = add(7.0, 6.99, "confirmed");
    let id7c = add(7.0, 6.99, "none");
    // another problem with a smaller score is not mixed in
    let mut x = pending_or(2.0, 1.5, "none");
    x.m = 5.0;
    let idx = store.insert(&x).unwrap();

    let leaders = |verified_only: bool| -> Vec<(f64, f64)> { store.best_per_p(4.0, 4.0, verified_only).unwrap().iter().map(|e| (e.p, e.id)).collect() };
    assert_eq!(leaders(false), [(2.0, id2a), (3.0, id3a), (4.0, id4b), (5.0, id5a), (6.0, id6a), (7.0, id7b)]);
    assert_eq!(leaders(true), [(2.0, id2a), (3.0, id3a), (4.0, id4a), (6.0, id6a), (7.0, id7b)]);
    let first = store.best_per_p(4.0, 4.0, false).unwrap().remove(0);
    assert_eq!(
        (first.p, first.id, first.name.as_str(), first.found_with.as_deref(), first.agent_note.as_str(), first.score, first.created_at.as_str(), first.verification.as_str()),
        (2.0, id2a, "P2", Some("hand"), "", 2.0, "2026-10-12T00:00:00.000Z", "none")
    );
    // the single-problem query agrees, and so does the listing of every problem
    for e in store.best_per_p(4.0, 4.0, false).unwrap() {
        assert_eq!(store.leader(4.0, 4.0, e.p).unwrap().unwrap().id, e.id);
    }
    let mut expected: Vec<(f64, f64, f64, f64, String, f64, String)> =
        store.best_per_p(4.0, 4.0, false).unwrap().into_iter().map(|e| (4.0, 4.0, e.p, e.id, e.name, e.score, e.verification)).collect();
    expected.push((4.0, 5.0, 2.0, idx, "P2".to_string(), 1.5, "none".to_string()));
    let listed: Vec<_> = store.leaders().unwrap().into_iter().map(|l| (l.n, l.m, l.p, l.id, l.name, l.score, l.verification)).collect();
    assert_eq!(listed, expected);
    assert_eq!(store.leader(4.0, 5.0, 2.0).unwrap().unwrap().id, idx);
    assert_eq!(store.pairs().unwrap().iter().map(|p| (p.n, p.m)).collect::<Vec<_>>(), [(4.0, 4.0), (4.0, 5.0)]);
    assert!(store.leader(4.0, 4.0, 8.0).unwrap().is_none());
    assert!(store.best_per_p(3.0, 3.0, false).unwrap().is_empty());
    // rejecting a leader hands the lead to the earliest of the remaining best
    assert!(store.remove(id7b).unwrap());
    assert_eq!(store.leader(4.0, 4.0, 7.0).unwrap().unwrap().id, id7c);
    assert_eq!(leaders(false).iter().find(|(p, _)| *p == 7.0).unwrap().1, id7c);
    // the count is of submissions received, not of what is still listed
    assert_eq!(store.count(4.0, 4.0, 7.0).unwrap(), 3.0);
}

// api.test.ts: "lists the leaders in pages that join up to the listing of all of them"
#[test]
fn lists_the_leaders_in_pages_that_join_up_to_the_listing_of_all_of_them() {
    let store = open(":memory:");
    assert!(store.leaders_after(None, 5.0).unwrap().is_empty());
    // entries as an older server left them: several to a problem, ties, claims and rejected rows
    let mut seed: i64 = 7;
    let mut rand = move || {
        seed = (seed * 48271) % 2147483647;
        seed as f64 / 2147483647.0
    };
    for _ in 0..400 {
        let pick = |xs: &[f64], r: f64| xs[(r * xs.len() as f64) as usize];
        let p = 1.0 + (rand() * 5.0).floor();
        let score = pick(&[1.0, 2.0, 3.0, 4.0, 2.5, 2.5 * (1.0 - SCORE_TIE / 2.0)], rand());
        let verification = ["none", "none", "pending", "confirmed", "rejected"][(rand() * 5.0) as usize];
        let mut e = pending_or(p, score, verification);
        e.n = pick(&[0.0, 3.0, 4.0, 12.0], rand());
        e.m = pick(&[0.0, 4.0, 5.0], rand());
        e.name = ["a", "b", "c"][(rand() * 3.0) as usize].to_string();
        store.insert(&e).unwrap();
    }
    let all = store.leaders().unwrap();
    assert!(all.len() > 40);
    let key = |l: &ProblemLeader| ProblemKey { n: l.n, m: l.m, p: l.p };
    for limit in [1usize, 2, 3, 7, 40, all.len() - 1, all.len(), all.len() + 1, 1000] {
        let mut pages: Vec<Vec<ProblemLeader>> = Vec::new();
        let mut after: Option<ProblemKey> = None;
        loop {
            let page = store.leaders_after(after, limit as f64).unwrap();
            let last = page.last().map(key);
            let short = page.len() < limit;
            pages.push(page);
            // a short page is the last
            if short {
                break;
            }
            after = last;
        }
        assert!(pages[..pages.len() - 1].iter().all(|p| p.len() == limit));
        assert_eq!(pages.concat(), all, "limit {limit}");
    }
    // from a problem that has no entry, the next one that has
    let gap = ProblemKey { n: 3.0, m: 5.0, p: 99.0 };
    let beyond = |l: &ProblemLeader| l.n > gap.n || (l.n == gap.n && (l.m > gap.m || (l.m == gap.m && l.p > gap.p)));
    assert!(all.iter().any(|l| !beyond(l)));
    assert_eq!(store.leaders_after(Some(gap), 1.0).unwrap(), vec![all.iter().find(|l| beyond(l)).unwrap().clone()]);
    assert!(store.leaders_after(Some(key(all.last().unwrap())), 10.0).unwrap().is_empty());
    assert!(matches!(store.leaders_after(None, 0.0), Err(StoreError::Range(_))));
    assert!(matches!(store.leaders_after(None, 1.5), Err(StoreError::Range(_))));
}

// api.test.ts: "keeps the leader alone, also when it is not first by score"
#[test]
fn keeps_the_leader_alone_also_when_it_is_not_first_by_score() {
    let store = open(":memory:");
    // the second is within the tolerance of the first, so the first stays leader though it is larger
    let ids: Vec<f64> = [3.0, 3.0 * (1.0 - SCORE_TIE / 2.0), 3.2, 3.1, 3.3].iter().map(|s| store.insert(&pending_or(9.0, *s, "none")).unwrap()).collect();
    // the others go in order of score
    assert_eq!(store.prune(4.0, 4.0, 9.0).unwrap(), vec![ids[1], ids[3], ids[2], ids[4]]);
    assert_eq!(store.leader(4.0, 4.0, 9.0).unwrap().unwrap().id, ids[0]);
    assert_eq!(store.get_many(&ids).unwrap().iter().map(|s| s.id).collect::<Vec<_>>(), [ids[0]]);
    assert_eq!(store.count(4.0, 4.0, 9.0).unwrap(), 5.0);
    assert!(store.prune(4.0, 4.0, 9.0).unwrap().is_empty());
}

// api.test.ts: "caps the ids of one store lookup"
#[test]
fn caps_the_ids_of_one_store_lookup() {
    let store = open(":memory:");
    assert!(store.get_many(&[]).unwrap().is_empty());
    let ids = |n: usize| (1..=n).map(|i| i as f64).collect::<Vec<f64>>();
    assert!(store.get_many(&ids(GET_MANY_LIMIT)).unwrap().is_empty());
    assert!(matches!(store.get_many(&ids(GET_MANY_LIMIT + 1)), Err(StoreError::Range(_))));
}
