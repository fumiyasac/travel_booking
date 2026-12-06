import { comparisonResolvers } from '../../graphql/resolvers/comparisonResolver';
import { Context } from '../../index';

const makePlan = (id: string) => ({
  id,
  title: `Plan ${id}`,
  description: 'desc',
  destination: 'Tokyo',
  country: 'Japan',
  region: 'Asia',
  latitude: 35.0,
  longitude: 139.0,
  price: 100000,
  discountPrice: null,
  durationDays: 5,
  maxParticipants: 10,
  currentBookings: 2,
  category: 'city',
  difficulty: 'easy',
  rating: 4.5,
  reviewCount: 50,
  isAvailable: true,
  availableFrom: null,
  availableTo: null,
  language: '日本語',
  meetingPoint: '',
  cancellationPolicy: '',
  minimumAge: null,
  tags: '["tokyo"]',
  images: [],
  highlights: [],
  includedItems: [],
  excludedItems: [],
  createdAt: new Date('2024-01-01'),
  updatedAt: new Date('2024-01-01'),
});

function makeCtx(loadMany: jest.Mock): Context {
  return {
    prisma: {} as any,
    currentUser: null,
    loaders: {
      planLoader: { load: jest.fn(), loadMany } as any,
      reviewLoader: {} as any,
      itineraryLoader: {} as any,
    },
  };
}

describe('comparePlans resolver', () => {
  test('1件: プランを1件返す', async () => {
    const plan = makePlan('p1');
    const loadMany = jest.fn().mockResolvedValue([plan]);
    const ctx = makeCtx(loadMany);

    const result = await comparisonResolvers.Query.comparePlans(
      {},
      { ids: ['p1'] },
      ctx,
    );

    expect(result).toHaveLength(1);
    expect(result[0].id).toBe('p1');
    expect(loadMany).toHaveBeenCalledWith(['p1']);
  });

  test('複数件: 4件までのプランをまとめて返す', async () => {
    const plans = ['p1', 'p2', 'p3', 'p4'].map(makePlan);
    const loadMany = jest.fn().mockResolvedValue(plans);
    const ctx = makeCtx(loadMany);

    const result = await comparisonResolvers.Query.comparePlans(
      {},
      { ids: ['p1', 'p2', 'p3', 'p4'] },
      ctx,
    );

    expect(result).toHaveLength(4);
    expect(loadMany).toHaveBeenCalledWith(['p1', 'p2', 'p3', 'p4']);
  });

  test('formatPlan が適用される: tags が配列、effectivePrice が計算される', async () => {
    const plan = makePlan('p1');
    const loadMany = jest.fn().mockResolvedValue([plan]);
    const ctx = makeCtx(loadMany);

    const result = await comparisonResolvers.Query.comparePlans(
      {},
      { ids: ['p1'] },
      ctx,
    );

    expect(Array.isArray(result[0].tags)).toBe(true);
    expect(result[0].tags).toEqual(['tokyo']);
    expect(result[0].effectivePrice).toBe(plan.price);
    expect(result[0].availableSpots).toBe(plan.maxParticipants - plan.currentBookings);
  });

  test('存在しないIDはnullとしてフィルタされる', async () => {
    const plan = makePlan('p1');
    const loadMany = jest.fn().mockResolvedValue([plan, null]);
    const ctx = makeCtx(loadMany);

    const result = await comparisonResolvers.Query.comparePlans(
      {},
      { ids: ['p1', 'nonexistent'] },
      ctx,
    );

    expect(result).toHaveLength(1);
    expect(result[0].id).toBe('p1');
  });

  test('DataLoader が Error を返したIDはフィルタされる', async () => {
    const plan = makePlan('p1');
    const loadMany = jest.fn().mockResolvedValue([plan, new Error('not found')]);
    const ctx = makeCtx(loadMany);

    const result = await comparisonResolvers.Query.comparePlans(
      {},
      { ids: ['p1', 'err-id'] },
      ctx,
    );

    expect(result).toHaveLength(1);
    expect(result[0].id).toBe('p1');
  });

  test('ids が空配列: BAD_USER_INPUT エラーを投げる', async () => {
    const loadMany = jest.fn();
    const ctx = makeCtx(loadMany);

    await expect(
      comparisonResolvers.Query.comparePlans({}, { ids: [] }, ctx),
    ).rejects.toMatchObject({ extensions: { code: 'BAD_USER_INPUT' } });
  });

  test('ids が5件以上: BAD_USER_INPUT エラーを投げる', async () => {
    const loadMany = jest.fn();
    const ctx = makeCtx(loadMany);

    await expect(
      comparisonResolvers.Query.comparePlans(
        {},
        { ids: ['p1', 'p2', 'p3', 'p4', 'p5'] },
        ctx,
      ),
    ).rejects.toMatchObject({ extensions: { code: 'BAD_USER_INPUT' } });

    expect(loadMany).not.toHaveBeenCalled();
  });
});
