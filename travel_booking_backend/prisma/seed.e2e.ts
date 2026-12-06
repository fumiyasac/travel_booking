/**
 * E2E テスト専用シードスクリプト。
 * travel_booking_e2e DB に最小限のテストデータを投入する。
 *
 * 実行: DATABASE_URL=mysql://root:password@127.0.0.1:3307/travel_booking_e2e \
 *       npx ts-node prisma/seed.e2e.ts
 */
import { PrismaClient } from '@prisma/client';
import bcrypt from 'bcryptjs';

const prisma = new PrismaClient();

async function main() {
  console.log('[E2E Seed] クリーンアップ中...');

  await prisma.booking.deleteMany();
  await prisma.user.deleteMany();
  await prisma.review.deleteMany();
  await prisma.itineraryActivity.deleteMany();
  await prisma.itineraryDay.deleteMany();
  await prisma.includedItem.deleteMany();
  await prisma.excludedItem.deleteMany();
  await prisma.travelPlanHighlight.deleteMany();
  await prisma.travelPlanImage.deleteMany();
  await prisma.travelPlan.deleteMany();

  // ── テストユーザー ──────────────────────────────────────────────
  const passwordHash = await bcrypt.hash('E2eTest123', 10);

  await prisma.user.create({
    data: {
      email: 'e2e@example.com',
      password: passwordHash,
      name: 'E2Eテストユーザー',
    },
  });

  console.log('[E2E Seed] ユーザー作成完了');

  // ── プラン 1: 東京シティツアー ──────────────────────────────────
  const tokyoPlan = await prisma.travelPlan.create({
    data: {
      title: '[E2E] 東京シティツアー3日間',
      description: 'E2Eテスト用プランです。東京の主要スポットを3日間で巡ります。',
      destination: '東京',
      country: '日本',
      region: 'アジア',
      latitude: 35.6762,
      longitude: 139.6503,
      price: 80000,
      durationDays: 3,
      maxParticipants: 10,
      currentBookings: 2,
      category: 'city',
      difficulty: 'easy',
      rating: 4.5,
      reviewCount: 20,
      isAvailable: true,
      language: '日本語',
      meetingPoint: '東京駅八重洲口',
      cancellationPolicy: '7日前まで全額返金',
      tags: '["東京","都市観光","観光"]',
      highlights: {
        create: [
          { text: '皇居東御苑ガイドツアー' },
          { text: '浅草寺・仲見世散策' },
          { text: '渋谷スクランブル交差点ウォーク' },
        ],
      },
      includedItems: {
        create: [
          { item: 'ガイド料' },
          { item: '昼食1回' },
        ],
      },
      excludedItems: {
        create: [
          { item: '交通費' },
          { item: '個人的な買い物' },
        ],
      },
    },
  });

  // ── プラン 2: 京都文化体験 ──────────────────────────────────────
  const kyotoPlan = await prisma.travelPlan.create({
    data: {
      title: '[E2E] 京都文化体験2日間',
      description: 'E2Eテスト用プランです。古都京都の寺社・文化を2日間で体験します。',
      destination: '京都',
      country: '日本',
      region: 'アジア',
      latitude: 35.0116,
      longitude: 135.7681,
      price: 60000,
      durationDays: 2,
      maxParticipants: 8,
      currentBookings: 1,
      category: 'cultural',
      difficulty: 'easy',
      rating: 4.8,
      reviewCount: 35,
      isAvailable: true,
      language: '日本語',
      meetingPoint: '京都駅中央口',
      cancellationPolicy: '5日前まで全額返金',
      tags: '["京都","文化","寺社","歴史"]',
      highlights: {
        create: [
          { text: '伏見稲荷大社・千本鳥居' },
          { text: '嵐山竹林の道' },
          { text: '金閣寺拝観' },
        ],
      },
      includedItems: {
        create: [
          { item: 'ガイド料' },
          { item: '拝観料' },
        ],
      },
      excludedItems: {
        create: [
          { item: '交通費' },
          { item: '食事代' },
        ],
      },
    },
  });

  // ── プラン 3: 沖縄リゾート ──────────────────────────────────────
  await prisma.travelPlan.create({
    data: {
      title: '[E2E] 沖縄マリンリゾート4日間',
      description: 'E2Eテスト用プランです。沖縄の海とリゾートを満喫する4日間です。',
      destination: '那覇',
      country: '日本',
      region: 'アジア',
      latitude: 26.2124,
      longitude: 127.6809,
      price: 120000,
      durationDays: 4,
      maxParticipants: 6,
      currentBookings: 0,
      category: 'leisure',
      difficulty: 'easy',
      rating: 4.9,
      reviewCount: 42,
      isAvailable: true,
      language: '日本語',
      meetingPoint: '那覇空港国内線到着口',
      cancellationPolicy: '10日前まで全額返金',
      tags: '["沖縄","リゾート","海","マリンスポーツ"]',
      highlights: {
        create: [
          { text: '美ら海水族館見学' },
          { text: 'シュノーケリングツアー' },
          { text: '首里城見学' },
        ],
      },
      includedItems: {
        create: [
          { item: 'ガイド料' },
          { item: 'マリン器材レンタル' },
        ],
      },
      excludedItems: {
        create: [
          { item: '交通費' },
          { item: '食事代' },
        ],
      },
    },
  });

  console.log('[E2E Seed] プラン作成完了（3件）');
  console.log(`  - tokyoPlan.id: ${tokyoPlan.id}`);
  console.log(`  - kyotoPlan.id: ${kyotoPlan.id}`);
  console.log('[E2E Seed] 完了');
}

main()
  .catch((e) => {
    console.error('[E2E Seed] エラー:', e);
    process.exit(1);
  })
  .finally(() => prisma.$disconnect());
