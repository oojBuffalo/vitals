import Foundation
import Darwin
import IOKit

/// All reads and counter state are confined to this actor, away from the UI.
actor SystemSampler {
    private var previousCPU: [UInt32]?
    private var previousNetwork: [String: CounterPair] = [:]
    private var previousDisks: [UInt64: CounterPair] = [:]
    private var previousTime: TimeInterval?
    private var cachedVolumes: [Volume] = []
    private var lastVolumeRead: TimeInterval = -100

    func sample() -> Snapshot {
        let now = ProcessInfo.processInfo.systemUptime
        let elapsed = previousTime.map { now - $0 }
        previousTime = now
        var result = Snapshot()
        result.cpu = cpuUsage()
        readMemory(into: &result)
        let network = networkCounters()
        let disks = diskCounters()
        if let elapsed {
            result.network = rates(network, previous: previousNetwork, elapsed: elapsed)
            result.disk = rates(disks, previous: previousDisks, elapsed: elapsed)
        }
        previousNetwork = network
        previousDisks = disks
        if now - lastVolumeRead >= 30 {
            cachedVolumes = volumes()
            lastVolumeRead = now
        }
        result.volumes = cachedVolumes
        return result
    }

    private func rates<Key>(_ current: [Key: CounterPair], previous: [Key: CounterPair], elapsed: Double) -> Traffic? {
        let valid = current.compactMap { key, value in previous[key].flatMap { value.rate(since: $0, seconds: elapsed) } }
        guard !valid.isEmpty else { return nil }
        return Traffic(incoming: valid.reduce(0) { $0 + $1.incoming }, outgoing: valid.reduce(0) { $0 + $1.outgoing })
    }

    private func cpuUsage() -> Double? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard status == KERN_SUCCESS else { previousCPU = nil; return nil }
        let ticks = [info.cpu_ticks.0, info.cpu_ticks.1, info.cpu_ticks.2, info.cpu_ticks.3]
        defer { previousCPU = ticks }
        guard let old = previousCPU else { return nil }
        let delta = zip(ticks, old).map { Double($0 &- $1) }
        let total = delta.reduce(0, +)
        return total > 0 ? min(1, max(0, 1 - delta[Int(CPU_STATE_IDLE)] / total)) : 0
    }

    private func readMemory(into result: inout Snapshot) {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let status = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        if status == KERN_SUCCESS {
            let page = Double(vm_kernel_page_size)
            // Active + inactive includes reclaimable file cache. Internal pages are anonymous app memory.
            let app = max(0, Double(stats.internal_page_count) - Double(stats.purgeable_count))
            result.memoryUsed = min(result.memoryTotal, (app + Double(stats.wire_count) + Double(stats.compressor_page_count)) * page)
            result.compressed = Double(stats.compressor_page_count) * page
        }
        var swap = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        if sysctlbyname("vm.swapusage", &swap, &size, nil, 0) == 0 {
            result.swapUsed = Double(swap.xsu_used)
            result.swapTotal = Double(swap.xsu_total)
        }
    }

    private func networkCounters() -> [String: CounterPair] {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return [:] }
        defer { freeifaddrs(head) }
        var result: [String: CounterPair] = [:]
        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let node = cursor {
            defer { cursor = node.pointee.ifa_next }
            let item = node.pointee
            guard let address = item.ifa_addr, Int32(address.pointee.sa_family) == AF_LINK,
                  item.ifa_flags & UInt32(IFF_UP) != 0,
                  item.ifa_flags & UInt32(IFF_LOOPBACK) == 0,
                  let data = item.ifa_data else { continue }
            let name = String(cString: item.ifa_name)
            // Count physical Ethernet/Wi-Fi interfaces only: VPN/bridge traffic would double-count them.
            guard name.hasPrefix("en") else { continue }
            let stats = data.assumingMemoryBound(to: if_data.self).pointee
            result[name] = CounterPair(incoming: UInt64(stats.ifi_ibytes), outgoing: UInt64(stats.ifi_obytes))
        }
        return result
    }

    private func diskCounters() -> [UInt64: CounterPair] {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOBlockStorageDriver"), &iterator) == KERN_SUCCESS else { return [:] }
        defer { IOObjectRelease(iterator) }
        var result: [UInt64: CounterPair] = [:]
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            var id: UInt64 = 0
            guard IORegistryEntryGetRegistryEntryID(service, &id) == KERN_SUCCESS,
                  let stats = IORegistryEntryCreateCFProperty(service, "Statistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any],
                  let read = stats["Bytes (Read)"] as? NSNumber,
                  let write = stats["Bytes (Write)"] as? NSNumber else { continue }
            result[id] = CounterPair(incoming: read.uint64Value, outgoing: write.uint64Value)
        }
        return result
    }

    private func volumes() -> [Volume] {
        let keys: Set<URLResourceKey> = [.volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityKey, .volumeIsLocalKey]
        var urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: Array(keys), options: [.skipHiddenVolumes]) ?? []
        if !urls.contains(URL(fileURLWithPath: "/")) { urls.insert(URL(fileURLWithPath: "/"), at: 0) }
        return urls.compactMap { url in
            guard let values = try? url.resourceValues(forKeys: keys), values.volumeIsLocal == true,
                  let total = values.volumeTotalCapacity, total > 0,
                  let free = values.volumeAvailableCapacity else { return nil }
            return Volume(id: url.path, name: values.volumeName ?? url.lastPathComponent, total: Double(total), free: Double(free))
        }.sorted { $0.id < $1.id }
    }
}
