import 'bidding_time.dart';
import 'customer_policy.dart';

typedef BidData = Map<String, dynamic>;
bool validOffer(String price) =>
    price.trim().isNotEmpty &&
    validBudget(price) &&
    double.parse(price).isFinite;
bool canDecide(String uid, String jobId, BidData job, BidData bid,
    {required bool accept}) {
  final worker = bid['workerId'];
  return !expired(job) &&
      uid.isNotEmpty &&
      job['customerId'] == uid &&
      job['status'] == 'open' &&
      bid['jobId'] == jobId &&
      bid['status'] == 'pending' &&
      worker is String &&
      worker.isNotEmpty &&
      worker != uid &&
      (!accept || validOffer('${bid["amount"]}'));
}

String bidOutcome(String id, BidData bid, BidData job) {
  if (bid['status'] != 'pending') return bid['status']?.toString() ?? 'unknown';
  if (expired(job)) return 'expired';
  if (job['status'] == 'cancelled') return 'cancelled';
  if (job['status'] == 'assigned' || job['status'] == 'completed') {
    final winner = job['acceptedBidId'];
    return (winner != null ? winner == id : job['workerId'] == bid['workerId'])
        ? 'accepted'
        : 'rejected';
  }
  return 'pending';
}

int compareOffers(BidData a, BidData b) {
  final pending = (a['status'] == 'pending' ? 0 : 1)
      .compareTo(b['status'] == 'pending' ? 0 : 1);
  if (pending != 0) return pending;
  double amount(BidData d) => validOffer('${d["amount"]}')
      ? double.parse('${d["amount"]}')
      : double.infinity;
  return amount(a).compareTo(amount(b));
}

bool canRevise(String uid, BidData bid, BidData job) =>
    uid.isNotEmpty &&
    bid['workerId'] == uid &&
    bid['status'] == 'pending' &&
    job['status'] == 'open' &&
    !expired(job);
