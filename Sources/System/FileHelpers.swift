/*
 This source file is part of the Swift System open source project

 Copyright (c) 2020 Apple Inc. and the Swift System project authors
 Licensed under Apache License v2.0 with Runtime Library Exception

 See https://swift.org/LICENSE.txt for license information
*/

@available(System 0.0.1, *)
extension FileDescriptor {
  /// Reports both an operation failure and the failure to close its descriptor.
  public struct CloseAfterError: Error {
    public let operationError: any Error
    public let closeError: any Error

    public init(operationError: any Error, closeError: any Error) {
      self.operationError = operationError
      self.closeError = closeError
    }
  }

  /// Runs a closure and then closes the file descriptor, even if an error occurs.
  ///
  /// - Parameter body: The closure to run.
  ///   If the closure throws an error,
  ///   this method closes the file descriptor before it rethrows that error.
  ///
  /// - Returns: The value returned by the closure.
  ///
  /// If `body` throws an error
  /// or an error occurs while closing the file descriptor,
  /// this method rethrows that error.
  public func closeAfter<R>(_ body: () throws -> R) throws -> R {
    // No underscore helper, since the closure's throw isn't necessarily typed.
    let result: R
    do {
      result = try body()
    } catch let operationError {
      do {
        try self.close()
      } catch let closeError {
        throw CloseAfterError(
          operationError: operationError,
          closeError: closeError
        )
      }
      throw operationError
    }
    try self.close()
    return result
  }

  /// Writes a sequence of bytes to the current offset
  /// and then updates the offset.
  ///
  /// - Parameter sequence: The bytes to write.
  /// - Returns: The number of bytes written, equal to the number of elements in `sequence`.
  ///
  /// This method either writes the entire contents of `sequence`,
  /// or throws an error if only part of the content was written.
  ///
  /// Writes to the position associated with this file descriptor, and
  /// increments that position by the number of bytes written.
  /// See also ``seek(offset:from:)``.
  ///
  /// This generic fallback materializes `sequence` into one temporary buffer.
  /// Use the array, array-slice, contiguous-array, or raw-buffer overload to
  /// borrow existing contiguous storage without an additional copy.
  @_alwaysEmitIntoClient
  @discardableResult
  public func writeAll<S: Sequence>(
    _ sequence: S
  ) throws -> Int where S.Element == UInt8 {
    return try _systemGetInt(_writeAll(sequence))
  }

  @_alwaysEmitIntoClient
  @discardableResult
  public func writeAll(_ bytes: [UInt8]) throws -> Int {
    try bytes.withUnsafeBytes { buffer in
      try writeAll(buffer)
    }
  }

  @_alwaysEmitIntoClient
  @discardableResult
  public func writeAll(_ bytes: ArraySlice<UInt8>) throws -> Int {
    try bytes.withUnsafeBufferPointer { buffer in
      try writeAll(UnsafeRawBufferPointer(buffer))
    }
  }

  @_alwaysEmitIntoClient
  @discardableResult
  public func writeAll(_ bytes: ContiguousArray<UInt8>) throws -> Int {
    try bytes.withUnsafeBufferPointer { buffer in
      try writeAll(UnsafeRawBufferPointer(buffer))
    }
  }

  /// Writes every byte in a borrowed contiguous buffer.
  ///
  /// The buffer is borrowed for the duration of this synchronous operation and
  /// is not copied or retained.
  @_alwaysEmitIntoClient
  @discardableResult
  public func writeAll(_ buffer: UnsafeRawBufferPointer) throws -> Int {
    try _systemGetInt(_writeAll(buffer))
  }

  @usableFromInline
  internal func _writeAll<S: Sequence>(
    _ sequence: S
  ) -> Result<Int, Errno> where S.Element == UInt8 {
    let bytes = [UInt8](sequence)
    return bytes.withUnsafeBytes { _writeAll($0) }
  }

  @usableFromInline
  internal func _writeAll(
    _ buffer: UnsafeRawBufferPointer
  ) -> Result<Int, Errno> {
    var index = 0
    while index < buffer.count {
      // The caller owns the storage throughout this synchronous loop. The
      // checked offset and remaining count keep the derived pointer in bounds,
      // and the pointer does not escape the syscall boundary.
      let start = buffer.baseAddress.map { $0.advanced(by: index) }
      let remaining = UnsafeRawBufferPointer(
        start: start,
        count: buffer.count - index
      )
      switch _write(remaining, retryOnInterrupt: true) {
      case .success(let numBytes):
        guard numBytes > 0 else { return .failure(.ioError) }
        index += numBytes
      case .failure(let error): return .failure(error)
      }
    }
    assert(index == buffer.count)
    return .success(buffer.count)
  }

  /// Writes a sequence of bytes to the given offset.
  ///
  /// - Parameters:
  ///   - offset: The file offset where writing begins.
  ///   - sequence: The bytes to write.
  /// - Returns: The number of bytes written, equal to the number of elements in `sequence`.
  ///
  /// This method either writes the entire contents of `sequence`,
  /// or throws an error if only part of the content was written.
  /// Unlike ``writeAll(_:)``,
  /// this method preserves the file descriptor's existing offset.
  ///
  /// This generic fallback materializes `sequence` into one temporary buffer.
  /// Use the array, array-slice, contiguous-array, or raw-buffer overload to
  /// borrow existing contiguous storage without an additional copy.
  @_alwaysEmitIntoClient
  @discardableResult
  public func writeAll<S: Sequence>(
    toAbsoluteOffset offset: Int64, _ sequence: S
  ) throws -> Int where S.Element == UInt8 {
    try _systemGetInt(_writeAll(toAbsoluteOffset: offset, sequence))
  }

  @_alwaysEmitIntoClient
  @discardableResult
  public func writeAll(
    toAbsoluteOffset offset: Int64,
    _ bytes: [UInt8]
  ) throws -> Int {
    try bytes.withUnsafeBytes { buffer in
      try writeAll(toAbsoluteOffset: offset, buffer)
    }
  }

  @_alwaysEmitIntoClient
  @discardableResult
  public func writeAll(
    toAbsoluteOffset offset: Int64,
    _ bytes: ArraySlice<UInt8>
  ) throws -> Int {
    try bytes.withUnsafeBufferPointer { buffer in
      try writeAll(
        toAbsoluteOffset: offset,
        UnsafeRawBufferPointer(buffer)
      )
    }
  }

  @_alwaysEmitIntoClient
  @discardableResult
  public func writeAll(
    toAbsoluteOffset offset: Int64,
    _ bytes: ContiguousArray<UInt8>
  ) throws -> Int {
    try bytes.withUnsafeBufferPointer { buffer in
      try writeAll(
        toAbsoluteOffset: offset,
        UnsafeRawBufferPointer(buffer)
      )
    }
  }

  /// Writes every byte in a borrowed contiguous buffer at an absolute offset.
  ///
  /// The buffer is borrowed for the duration of this synchronous operation and
  /// is not copied or retained.
  @_alwaysEmitIntoClient
  @discardableResult
  public func writeAll(
    toAbsoluteOffset offset: Int64,
    _ buffer: UnsafeRawBufferPointer
  ) throws -> Int {
    try _systemGetInt(_writeAll(toAbsoluteOffset: offset, buffer))
  }

  @usableFromInline
  internal func _writeAll<S: Sequence>(
    toAbsoluteOffset offset: Int64, _ sequence: S
  ) -> Result<Int, Errno> where S.Element == UInt8 {
    let bytes = [UInt8](sequence)
    return bytes.withUnsafeBytes {
      _writeAll(toAbsoluteOffset: offset, $0)
    }
  }

  @usableFromInline
  internal func _writeAll(
    toAbsoluteOffset offset: Int64,
    _ buffer: UnsafeRawBufferPointer
  ) -> Result<Int, Errno> {
    if !buffer.isEmpty {
      let (_, overflow) = offset.addingReportingOverflow(
        Int64(buffer.count - 1)
      )
      guard !overflow else { return .failure(.overflow) }
    }

    var index = 0
    while index < buffer.count {
      // The caller owns the storage throughout this synchronous loop. The
      // checked offset and remaining count keep the derived pointer in bounds,
      // and the pointer does not escape the syscall boundary.
      let start = buffer.baseAddress.map { $0.advanced(by: index) }
      let remaining = UnsafeRawBufferPointer(
        start: start,
        count: buffer.count - index
      )
      switch _write(
        toAbsoluteOffset: offset + Int64(index),
        remaining,
        retryOnInterrupt: true
      ) {
      case .success(let numBytes):
        guard numBytes > 0 else { return .failure(.ioError) }
        index += numBytes
      case .failure(let error): return .failure(error)
      }
    }
    assert(index == buffer.count)
    return .success(buffer.count)
  }
}
