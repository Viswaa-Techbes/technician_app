const mongoose = require('mongoose');

const systemSettingSchema = new mongoose.Schema(
  {
    key: {
      type: String,
      required: true,
      unique: true,
      default: 'global',
    },
    travelRatePerKm: {
      type: Number,
      default: 5,
      min: 0,
    },
    updatedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
  },
  { timestamps: true }
);

systemSettingSchema.statics.getTravelRatePerKm = async function getTravelRatePerKm() {
  const doc = await this.findOne({ key: 'global' }).lean();
  if (doc && typeof doc.travelRatePerKm === 'number' && !Number.isNaN(doc.travelRatePerKm)) {
    return doc.travelRatePerKm;
  }
  return 5;
};

module.exports = mongoose.model('SystemSetting', systemSettingSchema);
