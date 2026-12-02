/// A haulage request: someone needs produce or inputs moved, a transporter
/// picks it up.
class TransportJob {
  final String id;
  final String requesterId;
  final String requesterName;
  final String cargo;
  final String quantity;
  final String origin;
  final String destination;
  final DateTime pickupDate;
  final String status; // open | accepted | completed | cancelled
  final String? transporterId;
  final String? transporterName;
  final DateTime createdAt;

  const TransportJob({
    required this.id,
    required this.requesterId,
    required this.requesterName,
    required this.cargo,
    required this.quantity,
    required this.origin,
    required this.destination,
    required this.pickupDate,
    required this.status,
    required this.createdAt,
    this.transporterId,
    this.transporterName,
  });

  bool get isOpen => status == 'open';
  bool get isAccepted => status == 'accepted';

  factory TransportJob.fromMap(String id, Map<String, dynamic> d) {
    DateTime date(String key) =>
        DateTime.tryParse(d[key] as String? ?? '') ?? DateTime.now();
    return TransportJob(
      id: id,
      requesterId: d['requesterId'] as String? ?? '',
      requesterName: d['requesterName'] as String? ?? '',
      cargo: d['cargo'] as String? ?? '',
      quantity: d['quantity'] as String? ?? '',
      origin: d['origin'] as String? ?? '',
      destination: d['destination'] as String? ?? '',
      pickupDate: date('pickupDate'),
      status: d['status'] as String? ?? 'open',
      transporterId: d['transporterId'] as String?,
      transporterName: d['transporterName'] as String?,
      createdAt: date('createdAt'),
    );
  }
}
