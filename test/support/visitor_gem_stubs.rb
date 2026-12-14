# Stand-ins for the spree_experiments and crowdfunding gems, which this app does not install: just
# enough of Spree::Assignment, Spree::SubjectAlias and Spree::Pledge for the visitors pages.
module VisitorGemStubs
  # An Array that answers the few relation calls the visitors code makes on a model.
  class Rows < Array
    def order(*)
      self
    end

    def limit(count)
      Rows.new(first(count))
    end
  end

  def fake_model(*attributes)
    Class.new do
      singleton_class.attr_accessor :records
      attr_accessor(*attributes)

      def self.create(**attrs)
        record = new
        attrs.each { |key, value| record.public_send("#{key}=", value) }
        (self.records ||= []) << record
        record
      end

      def self.where(conditions)
        Rows.new((records || []).select { |r| conditions.all? { |key, value| Array(value).include?(r.public_send(key)) } })
      end
    end
  end

  def with_stubbed_spree_constants(**constants)
    constants.each { |name, klass| Spree.const_set(name, klass) }
    yield
  ensure
    constants.each_key { |name| Spree.send(:remove_const, name) if Spree.const_defined?(name, false) }
  end
end
