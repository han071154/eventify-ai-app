const { getSupabase } = require('../config/supabase');
const { getGeminiModel } = require('../config/gemini');

function buildFallbackSuggestions({ packages, items, eventType, budget, guestCount, style }) {
  const maxBudget = Number(budget) || 15000000;
  const typeLower = (eventType || '').toLowerCase();

  const scored = (packages || []).map((p) => {
    const price = Number(p.base_price);
    const catLower = (p.category || '').toLowerCase();
    const matchesCategory =
      (typeLower.includes('cưới') || typeLower.includes('kỷ niệm')) && catLower.includes('cưới')
        ? true
        : typeLower.includes(catLower) || catLower.includes(typeLower);
    const priceScore = price <= maxBudget ? 2 : Math.max(0, 1 - (price - maxBudget) / maxBudget);
    const score = (matchesCategory ? 5 : 0) + priceScore + Number(p.rating || 4.8) * 0.2;
    return { p, price, score };
  });

  scored.sort((a, b) => b.score - a.score);
  const top = scored.slice(0, 3);
  const availableItems = (items || []).map((i) => ({ ...i, unit_price: Number(i.unit_price) }));

  const recommendations = top.map((entry, idx) => {
    const pkg = entry.p;
    const remain = maxBudget - entry.price;
    const extras = [];
    if (remain >= 2500000 && availableItems.length > 0) {
      const candidate = availableItems[idx % availableItems.length];
      if (candidate.unit_price <= remain + 1500000) {
        extras.push({
          item: candidate,
          quantity: 1,
          reason: `Bổ sung hoàn hảo cho phong cách ${style || 'Sang trọng'} với ${guestCount} khách.`,
        });
      }
    }
    const estimatedTotal =
      entry.price + extras.reduce((s, e) => s + e.item.unit_price * e.quantity, 0);

    return {
      package: {
        ...pkg,
        base_price: entry.price,
        rating: Number(pkg.rating || 4.9),
        guest_range: pkg.guest_range || '50–150 khách',
      },
      reason: `Phù hợp cho ${eventType} quy mô ${guestCount} khách theo phong cách ${style || 'Sang trọng'}, tối ưu sát ngân sách ${maxBudget.toLocaleString('vi-VN')}₫.`,
      extra_items: extras,
      estimated_total: estimatedTotal,
    };
  });

  return {
    recommendations,
    tips: [
      'Đặt cọc 30% sớm trước 2–3 tuần để giữ ekip và ưu tiên lịch đẹp.',
      'Dùng mã EVENTIFY10 hoặc VIP20 tại bước đặt lịch để tối ưu thêm chi phí.',
    ],
  };
}

function buildFallbackTimeline({ eventType, packageName, guestCount, startTime }) {
  const start = startTime || '18:00';
  return {
    title: `Kịch bản ${eventType || 'Sự kiện'} — ${packageName || 'Eventify AI'}`,
    timeline: [
      { time: '17:00 - 17:30', title: 'Kiểm tra & Test kỹ thuật', description: 'Ekip hoàn tất setup sân khấu, test âm thanh, ánh sáng và màn hình LED.' },
      { time: `17:30 - ${start}`, title: 'Đón khách & Check-in', description: `Chụp ảnh tại backdrop/gallery cho ${guestCount || 50} khách, phục vụ tiệc trà nhẹ.` },
      { time: `${start} - 18:30`, title: 'Khai mạc chương trình', description: 'MC chào mừng, giới thiệu lý do tổ chức và phát biểu/nghi thức chính.' },
      { time: '18:30 - 19:45', title: 'Tiệc chính & Giao lưu', description: 'Dùng tiệc kết hợp biểu diễn Acoustic/DJ nhẹ nhàng tạo không khí ấm cúng.' },
      { time: '19:45 - 20:30', title: 'Minigame & Khoảnh khắc cao trào', description: 'Tổ chức trò chơi tương tác, bốc thăm/cắt bánh và chụp ảnh tập thể.' },
      { time: '20:30 - 21:00', title: 'Bế mạc & Tiễn khách', description: 'Gửi lời cảm ơn, tặng quà lưu niệm và hoàn tất nghiệm thu sự kiện.' },
    ],
    checklist_prep: [
      'Chốt danh sách khách mời chính thức trước sự kiện 3 ngày.',
      'Gửi file nhạc nền / slide trình chiếu / ảnh kỷ niệm cho điều phối viên.',
      'Xác nhận sơ đồ chỗ ngồi và thực đơn với địa điểm tổ chức.',
      'Chuẩn bị quà tặng minigame hoặc thiệp cảm ơn khách mời.',
    ],
  };
}

exports.suggestPackage = async (req, res, next) => {
  try {
    const { eventType, budget, guestCount, style, notes } = req.body;
    if (!eventType || !budget || !guestCount) {
      return res.status(400).json({
        message: 'Vui lòng cung cấp loại sự kiện, ngân sách dự kiến và số lượng khách.',
      });
    }

    const supabase = getSupabase();
    const [{ data: packages, error: pkgErr }, { data: items, error: itemErr }] = await Promise.all([
      supabase
        .from('event_packages')
        .select('id, name, category, description, base_price, rating, guest_range, image_url')
        .eq('is_active', true),
      supabase
        .from('service_items')
        .select('id, name, category, description, unit_price, unit')
        .eq('is_active', true),
    ]);

    if (pkgErr) throw pkgErr;
    if (itemErr) throw itemErr;

    const apiKey = process.env.GEMINI_API_KEY || '';
    const hasRealKey = apiKey && !apiKey.includes('your-gemini-api-key');

    if (hasRealKey) {
      try {
        const model = getGeminiModel();
        const prompt = `
Bạn là chuyên gia tư vấn tổ chức sự kiện cao cấp của Eventify AI tại Việt Nam.
Hãy phân tích nhu cầu khách hàng và đề xuất 2 đến 3 phương án gói sự kiện phù hợp nhất (xếp theo độ phù hợp giảm dần) TỪ ĐÚNG DANH SÁCH DATABASE DƯỚI ĐÂY.

Nhu cầu khách hàng:
- Loại sự kiện: ${eventType}
- Ngân sách tối đa: ${Number(budget).toLocaleString('vi-VN')} VNĐ
- Số lượng khách: ${guestCount} khách
- Phong cách mong muốn: ${style || 'Sang trọng, tinh tế'}
- Ghi chú thêm: ${notes || 'Không có'}

Danh sách gói sự kiện hiện có:
${JSON.stringify(packages || [], null, 2)}

Danh sách hạng mục dịch vụ lẻ có thể thêm:
${JSON.stringify(items || [], null, 2)}

Trả về JSON đúng cấu trúc sau (không thêm markdown):
{
  "recommendations": [
    {
      "recommended_package_id": "uuid của gói phù hợp",
      "reason": "Giải thích ngắn gọn tại sao AI đề xuất gói này (2-3 câu tiếng Việt)",
      "extra_items": [
        {
          "item_id": "uuid của hạng mục lẻ",
          "quantity": 1,
          "reason": "Lý do nên thêm"
        }
      ],
      "estimated_total": 0
    }
  ],
  "tips": ["Lời khuyên tối ưu 1", "Lời khuyên tối ưu 2"]
}
`;
        const result = await model.generateContent(prompt);
        const parsed = JSON.parse(result.response.text());

        const pkgMap = new Map((packages || []).map((p) => [p.id, p]));
        const itemMap = new Map((items || []).map((i) => [i.id, i]));

        const recommendations = (parsed.recommendations || [])
          .slice(0, 3)
          .map((rec) => {
            const matchedPackage = pkgMap.get(rec.recommended_package_id) || null;
            const enrichedExtras = (rec.extra_items || [])
              .filter((ei) => itemMap.has(ei.item_id))
              .map((ei) => {
                const dbItem = itemMap.get(ei.item_id);
                return {
                  item: { ...dbItem, unit_price: Number(dbItem.unit_price) },
                  quantity: Math.max(1, Number(ei.quantity) || 1),
                  reason: ei.reason || '',
                };
              });

            const computedTotal =
              (matchedPackage ? Number(matchedPackage.base_price) : 0) +
              enrichedExtras.reduce((sum, e) => sum + e.item.unit_price * e.quantity, 0);

            return {
              package: matchedPackage
                ? {
                    ...matchedPackage,
                    base_price: Number(matchedPackage.base_price),
                    rating: Number(matchedPackage.rating || 4.9),
                    guest_range: matchedPackage.guest_range || '50–150 khách',
                  }
                : null,
              reason: rec.reason || '',
              extra_items: enrichedExtras,
              estimated_total: computedTotal || Number(rec.estimated_total) || 0,
            };
          })
          .filter((r) => r.package !== null || r.extra_items.length > 0);

        if (recommendations.length > 0) {
          return res.json({
            recommendations,
            tips: Array.isArray(parsed.tips) ? parsed.tips : [],
          });
        }
      } catch (geminiErr) {
        console.warn('[Gemini Fallback] Chuyển sang gợi ý nội bộ:', geminiErr.message);
      }
    }

    return res.json(
      buildFallbackSuggestions({ packages, items, eventType, budget, guestCount, style })
    );
  } catch (err) {
    return next(err);
  }
};

exports.generateTimeline = async (req, res, next) => {
  try {
    const { eventType, guestCount, style, packageName, startTime, notes } = req.body;
    const apiKey = process.env.GEMINI_API_KEY || '';
    const hasRealKey = apiKey && !apiKey.includes('your-gemini-api-key');

    if (hasRealKey) {
      try {
        const model = getGeminiModel();
        const prompt = `
Bạn là đạo diễn sự kiện chuyên nghiệp của Eventify AI tại Việt Nam.
Hãy lập kịch bản & timeline chi tiết theo từng khung giờ (Đón khách, Khai mạc, Tiệc chính, Minigame, Bế mạc) kèm danh sách việc cần chuẩn bị cho sự kiện:
- Loại sự kiện: ${eventType || 'Sự kiện'}
- Gói dịch vụ: ${packageName || 'Tiêu chuẩn'}
- Số khách: ${guestCount || 50} khách
- Phong cách: ${style || 'Sang trọng'}
- Giờ bắt đầu: ${startTime || '18:00'}
- Ghi chú thêm: ${notes || 'Không có'}

Trả về JSON đúng cấu trúc sau (không thêm markdown):
{
  "title": "Kịch bản chương trình ...",
  "timeline": [
    {
      "time": "17:30 - 18:00",
      "title": "Đón khách & Check-in",
      "description": "Chụp ảnh tại backdrop, phục vụ tiệc trà nhẹ."
    }
  ],
  "checklist_prep": [
    "Xác nhận danh sách khách mời trước 3 ngày",
    "Kiểm tra micro, loa và ánh sáng sân khấu"
  ]
}
`;
        const result = await model.generateContent(prompt);
        const parsed = JSON.parse(result.response.text());
        return res.json({
          title: parsed.title || `Kịch bản ${eventType || 'sự kiện'} — ${packageName || 'Eventify AI'}`,
          timeline: Array.isArray(parsed.timeline) ? parsed.timeline : [],
          checklist_prep: Array.isArray(parsed.checklist_prep) ? parsed.checklist_prep : [],
        });
      } catch (geminiErr) {
        console.warn('[Gemini Timeline Fallback]:', geminiErr.message);
      }
    }

    return res.json(buildFallbackTimeline({ eventType, packageName, guestCount, startTime }));
  } catch (err) {
    return next(err);
  }
};
