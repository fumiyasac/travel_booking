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

function makeCtx(findMany: jest.Mock): Context {
  return {
    prisma: {
      travelPlan: { findMany } as any,
    } as any,
    currentUser: null,
    loaders: {} as any,
  };
}

describe('comparePlans resolver', () => {
  test('1件: プランを1件返す', async () => {
    const plan = makePlan('p1');
    const findMany = jest.fn().mockResolvedValue([plan]);
    const ctx = makeCtx(findMany);

    const result = await comparisonResolvers.Query.comparePlans(
      {},
      { ids: ['p1'] },
      ctx,
    );

    expect(result).toHaveLength(1);
    expect(result[0].id).toBe('p1');
    expect(findMany).toHaveBeenCalledWith({ where: { id: { in: ['p1'] } } });
  });

  test('複数件: 4件までのプランをまとめて返す', async () => {
    const plans = ['p1', 'p2', 'p3', 'p4'].map(makePlan);
    const findMany = jest.fn().mockResolvedValue(plans);
    const ctx = makeCtx(findMany);

    const result = await comparisonResolvers.Query.comparePlans(
      {},
      { ids: ['p1', 'p2', 'p3', 'p4'] },
      ctx,
    );

    expect(result).toHaveLength(4);
    expect(findMany).toHaveBeenCalledWith({
      where: { id: { in: ['p1', 'p2', 'p3', 'p4'] } },
    });
  });

  test('formatPlan が適用される: tags が配列、effectivePrice が計算される', async () => {
    const plan = makePlan('p1');
    const findMany = jest.fn().mockResolvedValue([plan]);
    const ctx = makeCtx(findMany);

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

  test('存在しないIDは結果に含まれない（findMany は存在するIDのみを返す）', async () => {
    const plan = makePlan('p1');
    // findMany は DB に存在するプランのみを返す
    const findMany = jest.fn().mockResolvedValue([plan]);
    const ctx = makeCtx(findMany);

    const result = await comparisonResolvers.Query.comparePlans(
      {},
      { ids: ['p1', 'nonexistent'] },
      ctx,
    );

    expect(result).toHaveLength(1);
    expect(result[0].id).toBe('p1');
  });

  test('ids が空配列: BAD_USER_INPUT エラーを投げる', async () => {
    const findMany = jest.fn();
    const ctx = makeCtx(findMany);

    await expect(
      comparisonResolvers.Query.comparePlans({}, { ids: [] }, ctx),
    ).rejects.toMatchObject({ extensions: { code: 'BAD_USER_INPUT' } });
    expect(findMany).not.toHaveBeenCalled();
  });

  test('ids が5件以上: BAD_USER_INPUT エラーを投げる', async () => {
    const findMany = jest.fn();
    const ctx = makeCtx(findMany);

    await expect(
      comparisonResolvers.Query.comparePlans(
        {},
        { ids: ['p1', 'p2', 'p3', 'p4', 'p5'] },
        ctx,
      ),
    ).rejects.toMatchObject({ extensions: { code: 'BAD_USER_INPUT' } });

    expect(findMany).not.toHaveBeenCalled();
  });
});
