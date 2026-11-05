import test from 'node:test'
import assert from 'node:assert/strict'

import {
  avoidRepeatFirst,
  filterBroken,
  trimFeed,
  withQueueKeys,
} from '../src/utils/feed.js'

function video(id, overrides = {}) {
  return {
    id,
    filename: `${id}.mp4`,
    relpath: `${id}.mp4`,
    type: 'video',
    favorite: false,
    ...overrides,
  }
}

function videos(...ids) {
  return ids.map((id) => video(id))
}

test('withQueueKeys assigns unique monotonic keys without mutating input', () => {
  const source = videos('a', 'b')
  const result = withQueueKeys(source, 4)

  assert.deepEqual(result.videos.map((item) => item.queueKey), [4, 5])
  assert.equal(result.nextKey, 6)
  assert.equal('queueKey' in source[0], false)
  assert.notEqual(result.videos[0], source[0])
})

test('trimFeed keeps small feeds and reports the removed slides', () => {
  const source = videos('a', 'b', 'c')

  const untouched = trimFeed(source, 1, 5)
  assert.equal(untouched.videos, source)
  assert.equal(untouched.activeIndex, 1)
  assert.equal(untouched.excess, 0)

  const atCap = trimFeed(source, 1, 3)
  assert.equal(atCap.videos, source)
  assert.equal(atCap.excess, 0)

  const trimmed = trimFeed(source, 2, 1)
  assert.deepEqual(trimmed.videos.map((item) => item.id), ['c'])
  assert.equal(trimmed.activeIndex, 0)
  assert.equal(trimmed.excess, 2)
  assert.deepEqual(source.map((item) => item.id), ['a', 'b', 'c'])
})

test('trimFeed clamps the active index at zero and ignores an infinite cap', () => {
  const source = videos('a', 'b', 'c', 'd')

  const trimmed = trimFeed(source, 0, 2)
  assert.deepEqual(trimmed.videos.map((item) => item.id), ['c', 'd'])
  assert.equal(trimmed.activeIndex, 0)
  assert.equal(trimmed.excess, 2)

  const unlimited = trimFeed(source, 3, Infinity)
  assert.equal(unlimited.videos, source)
  assert.equal(unlimited.activeIndex, 3)
  assert.equal(unlimited.excess, 0)
})

test('filterBroken keeps playable slides and never mutates the input', () => {
  const source = videos('a', 'b', 'c')
  const broken = new Set(['b'])

  const result = filterBroken(source, broken)
  assert.deepEqual(result.map((item) => item.id), ['a', 'c'])
  assert.equal(source.length, 3)
  assert.equal(broken.has('b'), true)
})

test('avoidRepeatFirst swaps the first slide across a round boundary', () => {
  const source = videos('a', 'b', 'c')

  const avoided = avoidRepeatFirst(source, 'a')
  assert.deepEqual(avoided.map((item) => item.id), ['b', 'a', 'c'])
  assert.deepEqual(source.map((item) => item.id), ['a', 'b', 'c'])

  const single = avoidRepeatFirst(videos('a'), 'a')
  assert.deepEqual(single.map((item) => item.id), ['a'])

  const repeated = avoidRepeatFirst(videos('a', 'a'), 'a')
  assert.deepEqual(repeated.map((item) => item.id), ['a', 'a'])
})
