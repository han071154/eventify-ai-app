const { getSupabase } = require('../config/supabase');
const { getGeminiModel } = require('../config/gemini');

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
        .select('id, name, category, description, base_price, image_url')
        .eq('is_active', true),
      supabase
        .from('service_items')
        .select('id, name, category, description, unit_price, unit')
        .eq('is_active', true),
    ]);

    if (pkgErr) throw pkgErr;
    if (itemErr) throw itemErr;

    const model = getGeminiModel();
    const prompt = `
Bạn là chuyên gia tư vấn tổ chức sự kiện của Eventify AI tại Việt Nam.
Hãy phân tích nhu cầu khách hàng và đề xuất 2 đến 3 phương án gói sự kiện phù hợp nhất (xếp theo độ phù hợp giảm dần) TỪ ĐÚNG DANH SÁCH DATABASE DƯỚI ĐÂY.

Nhu cầu khách hàng:
- Loại sự kiện: ${eventType}
- Ngân sách tối đa: ${Number(budget).toLocaleString('vi-VN')} VNĐ
- Số lượng khách: ${guestCount} khách
- Phong cách mong muốn: ${style || 'Hiện đại, tinh tế'}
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
    const rawText = result.response.text();
    const parsed = JSON.parse(rawText);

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
            ? { ...matchedPackage, base_price: Number(matchedPackage.base_price) }
            : null,
          reason: rec.reason || '',
          extra_items: enrichedExtras,
          estimated_total: computedTotal || Number(rec.estimated_total) || 0,
        };
      })
      .filter((r) => r.package !== null || r.extra_items.length > 0);

    return res.json({
      recommendations,
      tips: Array.isArray(parsed.tips) ? parsed.tips : [],
    });
  } catch (err) {
    return next(err);
  }
};
