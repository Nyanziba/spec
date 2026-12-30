---
title: Bounded read ahead and chunked sequences in Std.Stream
authors: [Nyanziba]
status: draft
touches: [lib.layers, api.std.stream (new)]
requires: [generator, concurrency-primitives, bytes]
related: [semaphore-queue]
---

# Bounded read ahead and chunked sequences in Std.Stream

## Summary

`Std.Stream` buffers a sequence with a limit on outstanding reads and keeps source order, errors and cleanup. It also walks pages with a continuation token and groups elements or bytes without collecting the entire sequence.

## Motivation

A consumer processing one page of a listing can overlap its work with fetching the next one. A plain `for` requests the next element only after its body finishes. In `for item <- source { queue.offer(item) }` the producer can fetch an extra element before blocking on a full queue. For a page of a remote listing this can mean an extra network request.

A producer that fails as a task interrupts the consumer even while values are waiting in the queue. Coordinating the bound, the order of failures and the lifetime of the task at each call site is error-prone.

## Proposal

```emel
import Std.Seq
import Std.Stream

fn batches(xs: List[Int]) -> List[List[Int]] {
  xs |> Seq.from_list |> Stream.buffer(capacity: 2) |> Stream.chunks(size: 3) |> Seq.to_list
}
```

### Syntax

The module is imported with `import Std.Stream`. All four functions use existing function and generator syntax.

### Meaning

The rules and signatures are in `[api.std.stream]`. Reserve space before asking for an element. A consumer can use zero capacity for demand-only traversal, or choose a positive capacity to overlap waits. The limit applies to elements requested by one buffer. The consumer can count pages instead of items by having its source yield a whole page as one element.

A token, including one on an empty page, determines whether pagination continues. A partial group is yielded only on normal completion. Applying `rechunk` before `buffer` bounds the bytes in buffered values by the product of the two arguments. A source can still retain the input it is splitting.

### Typing rules

All results use the sequence type of `[api.std.seq]`. The returned function has the errors and requirements of its source or page fetcher. Internal queues and tasks introduce no requirement for a host or for `Async`.

## Diagnostics

No diagnostic changes. A negative capacity or a nonpositive chunk size breaks a precondition and is a defect (`[lib.api-rules]`).

## Compatibility

Adding a module under `Std` reserves no file names. Programs that do not import it keep their meaning. No existing sequence function changes.

## Implementation

The prototype adds one source to the bundled modules of `emela-core`. A producer reserves a place before `next`, closes the value queue on completion and returns an `Exit` to the consumer. The consumer joins it after draining the queue. A scoped group closes the producer on early exit. The sequence operations need no new intrinsics or target-specific code.

A test with a slow consumer waits for the producer to use both places in a buffer of capacity two. The first item is in the consumer and exactly three upstream requests have started. An early break runs the source release before the consumer continues. Other tests cover failed sources with queued values, cancellation, pagination across empty pages and byte grouping across arbitrary input boundaries.

## Alternatives

- Collecting the input first excludes unbounded sources and delays the first output.
- Dropping older values when a buffer fills changes the sequence. A listing could then silently omit objects.
- A byte limit on arbitrary elements needs a measure of each element, available only after requesting it. `rechunk` gives an explicit bound on the size of each emitted byte sequence.
- Stopping at an empty page loses later results when a service filters a page before returning it.

## Prior art

[Kotlin Flow buffering](https://kotlinlang.org/api/kotlinx.coroutines/kotlinx-coroutines-core/kotlinx.coroutines.flow/buffer.html) separates the producer from the collector. [AWS SDK for Rust pagination](https://docs.aws.amazon.com/sdk-for-rust/latest/dg/paginating.html) exposes successive results through a stream. A [DynamoDB query](https://docs.aws.amazon.com/amazondynamodb/latest/developerguide/Query.Pagination.html) can return an empty page with a continuation key.

## Open questions
