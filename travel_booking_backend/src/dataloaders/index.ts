import DataLoader from 'dataloader';
import { PrismaClient } from '@prisma/client';

// ── planLoader ────────────────────────────────────────────────────────────────
// planId → TravelPlan（images / highlights / includedItems / excludedItems を含む）
// Booking.plan フィールドリゾルバから呼び出す。
// reviews / itinerary は reviewLoader / itineraryLoader が担当する。
function createPlanLoader(prisma: PrismaClient) {
  return new DataLoader<string, PrismaReturnType['plan'] | null>(
    async (ids: readonly string[]) => {
      const plans = await prisma.travelPlan.findMany({
        where: { id: { in: [...ids] } },
        include: {
          images: { orderBy: { displayOrder: 'asc' } },
          highlights: true,
          includedItems: true,
          excludedItems: true,
        },
      });

      const planMap = new Map(plans.map((p) => [p.id, p]));
      return ids.map((id) => planMap.get(id) ?? null);
    },
  );
}

// ── reviewLoader ──────────────────────────────────────────────────────────────
// planId → Review[]
// TravelPlan.reviews フィールドリゾルバから呼び出す。
function createReviewLoader(prisma: PrismaClient) {
  return new DataLoader<string, PrismaReturnType['reviews']>(
    async (planIds: readonly string[]) => {
      const reviews = await prisma.review.findMany({
        where: { planId: { in: [...planIds] } },
        orderBy: { createdAt: 'desc' },
      });

      const reviewMap = new Map<string, typeof reviews>(
        planIds.map((id) => [id, []]),
      );
      for (const review of reviews) {
        reviewMap.get(review.planId)?.push(review);
      }
      return planIds.map((id) => reviewMap.get(id) ?? []);
    },
  );
}

// ── itineraryLoader ───────────────────────────────────────────────────────────
// planId → ItineraryDay[]（activities を含む）
// TravelPlan.itinerary フィールドリゾルバから呼び出す。
function createItineraryLoader(prisma: PrismaClient) {
  return new DataLoader<string, PrismaReturnType['itinerary']>(
    async (planIds: readonly string[]) => {
      const days = await prisma.itineraryDay.findMany({
        where: { planId: { in: [...planIds] } },
        orderBy: { dayNumber: 'asc' },
        include: { activities: true },
      });

      const dayMap = new Map<string, typeof days>(
        planIds.map((id) => [id, []]),
      );
      for (const day of days) {
        dayMap.get(day.planId)?.push(day);
      }
      return planIds.map((id) => dayMap.get(id) ?? []);
    },
  );
}

// ── 型ヘルパー ────────────────────────────────────────────────────────────────

type Prisma = InstanceType<typeof PrismaClient>;
// eslint-disable-next-line @typescript-eslint/no-explicit-any
type PrismaReturnType = {
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  plan: any;
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  reviews: any[];
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  itinerary: any[];
};

// ── エクスポート ──────────────────────────────────────────────────────────────

export interface AppLoaders {
  planLoader: ReturnType<typeof createPlanLoader>;
  reviewLoader: ReturnType<typeof createReviewLoader>;
  itineraryLoader: ReturnType<typeof createItineraryLoader>;
}

/** リクエストごとに新しいローダーインスタンスを生成する。 */
export function createLoaders(prisma: Prisma): AppLoaders {
  return {
    planLoader: createPlanLoader(prisma),
    reviewLoader: createReviewLoader(prisma),
    itineraryLoader: createItineraryLoader(prisma),
  };
}
