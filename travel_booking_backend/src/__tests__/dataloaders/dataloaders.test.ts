import { createLoaders } from '../../dataloaders';
import { prismaMock, resetPrismaMocks } from '../helpers/prismaMock';

const now = new Date('2025-01-01T00:00:00Z');

const mockPlan1 = {
  id: 'plan-1',
  title: '東京エクスプローラー5日間',
  tags: '["観光"]',
  price: 150000,
  discountPrice: null,
  maxParticipants: 10,
  currentBookings: 2,
  createdAt: now,
  updatedAt: now,
  images: [],
  highlights: [],
  includedItems: [],
  excludedItems: [],
};

const mockPlan2 = {
  id: 'plan-2',
  title: 'バリ島リゾート7日間',
  tags: '["ビーチ"]',
  price: 280000,
  discountPrice: 250000,
  maxParticipants: 8,
  currentBookings: 3,
  createdAt: now,
  updatedAt: now,
  images: [],
  highlights: [],
  includedItems: [],
  excludedItems: [],
};

const mockReview1 = { id: 'rev-1', planId: 'plan-1', reviewerName: '田中', rating: 4.5, comment: 'よかった', travelDate: now, createdAt: now };
const mockReview2 = { id: 'rev-2', planId: 'plan-2', reviewerName: '佐藤', rating: 5.0, comment: '最高！', travelDate: now, createdAt: now };

const mockDay1 = { id: 'day-1', planId: 'plan-1', dayNumber: 1, title: '1日目', description: '観光', activities: [] };
const mockDay2 = { id: 'day-2', planId: 'plan-2', dayNumber: 1, title: '1日目', description: 'ビーチ', activities: [] };

describe('DataLoaders', () => {
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  let loaders: ReturnType<typeof createLoaders>;

  beforeEach(() => {
    resetPrismaMocks();
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    loaders = createLoaders(prismaMock as any);
  });

  // ── planLoader ──────────────────────────────────────────────────────────────
  describe('planLoader', () => {
    it('複数 ID を並行 load すると 1 回のクエリにまとまること', async () => {
      prismaMock.travelPlan.findMany.mockResolvedValue([mockPlan1, mockPlan2]);

      const [result1, result2] = await Promise.all([
        loaders.planLoader.load('plan-1'),
        loaders.planLoader.load('plan-2'),
      ]);

      expect(prismaMock.travelPlan.findMany).toHaveBeenCalledTimes(1);
      expect(prismaMock.travelPlan.findMany).toHaveBeenCalledWith(
        expect.objectContaining({
          where: { id: { in: expect.arrayContaining(['plan-1', 'plan-2']) } },
        }),
      );
      expect(result1?.id).toBe('plan-1');
      expect(result2?.id).toBe('plan-2');
    });

    it('同一 ID を複数回 load しても DB クエリは 1 回のみ（キャッシュ）', async () => {
      prismaMock.travelPlan.findMany.mockResolvedValue([mockPlan1]);

      const [r1, r2] = await Promise.all([
        loaders.planLoader.load('plan-1'),
        loaders.planLoader.load('plan-1'),
      ]);

      expect(prismaMock.travelPlan.findMany).toHaveBeenCalledTimes(1);
      expect(r1).toBe(r2);
    });

    it('存在しない ID は null を返すこと', async () => {
      prismaMock.travelPlan.findMany.mockResolvedValue([]);

      const result = await loaders.planLoader.load('nonexistent');

      expect(result).toBeNull();
    });

    it('一部の ID だけ存在する場合、存在しない ID は null になること', async () => {
      prismaMock.travelPlan.findMany.mockResolvedValue([mockPlan1]);

      const [r1, r2] = await Promise.all([
        loaders.planLoader.load('plan-1'),
        loaders.planLoader.load('plan-missing'),
      ]);

      expect(r1?.id).toBe('plan-1');
      expect(r2).toBeNull();
    });
  });

  // ── reviewLoader ────────────────────────────────────────────────────────────
  describe('reviewLoader', () => {
    it('複数プランのレビューを 1 回のクエリにまとめて取得すること', async () => {
      prismaMock.review.findMany.mockResolvedValue([mockReview1, mockReview2]);

      const [reviews1, reviews2] = await Promise.all([
        loaders.reviewLoader.load('plan-1'),
        loaders.reviewLoader.load('plan-2'),
      ]);

      expect(prismaMock.review.findMany).toHaveBeenCalledTimes(1);
      expect(prismaMock.review.findMany).toHaveBeenCalledWith(
        expect.objectContaining({
          where: { planId: { in: expect.arrayContaining(['plan-1', 'plan-2']) } },
        }),
      );
      expect(reviews1).toHaveLength(1);
      expect(reviews1[0].id).toBe('rev-1');
      expect(reviews2).toHaveLength(1);
      expect(reviews2[0].id).toBe('rev-2');
    });

    it('レビューのないプランは空配列を返すこと', async () => {
      prismaMock.review.findMany.mockResolvedValue([]);

      const reviews = await loaders.reviewLoader.load('plan-no-reviews');

      expect(reviews).toEqual([]);
    });

    it('同一プランのレビューが複数件ある場合、まとめてグループ化されること', async () => {
      const r1 = { ...mockReview1, id: 'rev-1' };
      const r2 = { ...mockReview1, id: 'rev-2' };
      prismaMock.review.findMany.mockResolvedValue([r1, r2]);

      const reviews = await loaders.reviewLoader.load('plan-1');

      expect(reviews).toHaveLength(2);
    });
  });

  // ── itineraryLoader ─────────────────────────────────────────────────────────
  describe('itineraryLoader', () => {
    it('複数プランの旅程を 1 回のクエリにまとめて取得すること', async () => {
      prismaMock.itineraryDay.findMany.mockResolvedValue([mockDay1, mockDay2]);

      const [days1, days2] = await Promise.all([
        loaders.itineraryLoader.load('plan-1'),
        loaders.itineraryLoader.load('plan-2'),
      ]);

      expect(prismaMock.itineraryDay.findMany).toHaveBeenCalledTimes(1);
      expect(prismaMock.itineraryDay.findMany).toHaveBeenCalledWith(
        expect.objectContaining({
          where: { planId: { in: expect.arrayContaining(['plan-1', 'plan-2']) } },
          include: { activities: true },
        }),
      );
      expect(days1[0].id).toBe('day-1');
      expect(days2[0].id).toBe('day-2');
    });

    it('旅程のないプランは空配列を返すこと', async () => {
      prismaMock.itineraryDay.findMany.mockResolvedValue([]);

      const days = await loaders.itineraryLoader.load('plan-no-itinerary');

      expect(days).toEqual([]);
    });

    it('activities を include して取得すること', async () => {
      prismaMock.itineraryDay.findMany.mockResolvedValue([]);

      await loaders.itineraryLoader.load('plan-1');

      expect(prismaMock.itineraryDay.findMany).toHaveBeenCalledWith(
        expect.objectContaining({ include: { activities: true } }),
      );
    });
  });
});
