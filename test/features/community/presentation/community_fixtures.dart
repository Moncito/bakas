import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/domain/community.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:bakas/features/community/domain/friend.dart';

import '../../../helpers/fake_friends_repository.dart';

// Communities and their posts for the Communities and Community tests.
// The test clock is Sunday 6 Dec 2026, noon (pump_app).

const gymRats = Community(
  id: 'c-gym',
  slug: 'gym-rats-ph',
  name: 'Gym rats PH',
  description: 'Show up, lift, leave a bakas. Any gym, any level.',
  topic: 'gym',
  color: '#3CCF6E',
  memberCount: 1204,
  joined: true,
);

const lakadLang = Community(
  id: 'c-walk',
  slug: 'lakad-lang',
  name: 'Lakad lang',
  description: 'Walks, steps, the long way home.',
  topic: 'walk',
  color: '#14B8A6',
  memberCount: 356,
  joined: true,
);

const dailyReaders = Community(
  id: 'c-read',
  slug: 'daily-readers',
  name: 'Daily readers',
  description:
      'A few pages a day counts. Share the book, the spot, the cup of '
      'coffee.',
  topic: 'read',
  color: '#FBC433',
  memberCount: 842,
);

const morningRunners = Community(
  id: 'c-run',
  slug: 'morning-runners',
  name: 'Morning runners',
  description: 'Before the heat.',
  topic: 'run',
  color: '#2AA8E8',
  memberCount: 1067,
);

const paolo = PublicProfile(
  userId: 'paolo',
  username: 'paolocruz',
  displayName: 'Paolo Cruz',
  squareLight: SquareLight.coral,
);

const bea = PublicProfile(
  userId: 'bea',
  username: 'beasantos',
  displayName: 'Bea Santos',
  squareLight: SquareLight.green,
);

FeedPost communityPost({
  required String id,
  PublicProfile author = bea,
  int streakDay = 61,
  int grooveCount = 15,
  bool grooved = false,
}) => FeedPost(
  id: id,
  author: author,
  habit: SharedHabit(id: '$id-habit', name: 'Gym', color: '#3CCF6E'),
  date: LocalDate.parse('2026-12-06'),
  createdAt: DateTime(2026, 12, 6, 10).toUtc(),
  photoPath: '${author.userId}/$id.jpg',
  streakDay: streakDay,
  strip: List.generate(feedStripDays, (i) => i.isEven),
  grooveCount: grooveCount,
  grooved: grooved,
);

/// The four communities (two joined), Gym rats with posts by Paolo and
/// Bea, Daily readers with one only members would see.
FakeFriendsRepository communitiesFriends({
  List<Community> communities = const [
    gymRats,
    lakadLang,
    dailyReaders,
    morningRunners,
  ],
}) => FakeFriendsRepository(
  people: const [paolo, bea],
  communities: communities,
  communityPosts: {
    gymRats.slug: [
      communityPost(id: 'g1', author: paolo, streakDay: 9, grooveCount: 4),
      communityPost(id: 'g2'),
    ],
    dailyReaders.slug: [communityPost(id: 'r1')],
  },
);
