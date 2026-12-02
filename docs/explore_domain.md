# Explore domain - Phase 13

Explore is a read model assembled from existing persisted domains. It does not
own tables. Laravel is responsible for visibility and active-status filtering;
Flutter never performs security filtering.

Ranking v1 is heuristic:

```text
Post = recency decay + likes * 3 + comments * 5 + followed author boost
Product = shorter recency decay + log(1 + sold count) * 4 + rating * 2
```

The hot window is seven days. Topic aggregation parses simple hashtags and a
small category keyword seed. This is intentionally not NLP, vector search, or
AI recommendation.

The mixed cursor encodes an offset over ranked candidates. Client append logic
deduplicates on `type + id`. Search `all` is sectioned; typed searches paginate.
The default `for_you` grid interleaves three ranked Posts with one ranked
Product so one domain cannot monopolize the first page; category-specific
filters do not apply this mix.
Indexes added in Phase 13 cover `users.display_name` and `products.name`; the
existing schema already indexes username, post creation time, and Product
status/category ordering.
