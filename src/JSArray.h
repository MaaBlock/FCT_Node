//
// Created by Administrator on 2025/6/17.
//

#ifndef JSARRAY_H
#define JSARRAY_H
namespace FCT::JS
{
    class Array {
    private:
        v8::Isolate* m_isolate;
        v8::Global<v8::Array> m_array;
        NodeEnvironment* m_env;

    public:
        Array() : m_isolate(nullptr), m_env(nullptr) {}
        Array(NodeEnvironment* env, v8::Isolate* isolate, v8::Global<v8::Array> array)
            : m_env(env), m_isolate(isolate), m_array(std::move(array)) {}

        Array(NodeEnvironment* env, v8::Isolate* isolate, v8::Local<v8::Array> array)
            : m_env(env), m_isolate(isolate) {
            m_array.Reset(isolate, array);
        }

        ~Array() {
            m_array.Reset();
        }

        Array(const Array&) = delete;
        Array& operator=(const Array&) = delete;

        Array(Array&& other) noexcept
            : m_isolate(other.m_isolate), m_array(std::move(other.m_array)), m_env(other.m_env) {
            other.m_env = nullptr;
            other.m_isolate = nullptr;
        }

        Array& operator=(Array&& other) noexcept {
            if (this != &other) {
                m_array.Reset();
                m_env = other.m_env;
                m_isolate = other.m_isolate;
                m_array = std::move(other.m_array);
                other.m_env = nullptr;
                other.m_isolate = nullptr;
            }
            return *this;
        }
        /**
          * @brief Get local handle to the JavaScript array
          * @return Local handle to the array
          */
        v8::Local<v8::Array> getLocalArray() const {
            return m_array.Get(m_isolate);
        }
        /**
          * @brief Convert array to Object
          * @return Object wrapper for the array
          * @details Arrays in JavaScript are objects, so this provides object interface
          */
        Object toObject() const {
            v8::Locker locker(m_isolate);
            v8::Isolate::Scope isolate_scope(m_isolate);
            v8::HandleScope handleScope(m_isolate);
            v8::Local<v8::Object> obj = getLocalArray().As<v8::Object>();
            return Object(m_env, m_isolate, v8::Global<v8::Object>(m_isolate, obj));
        }
        /**
          * @brief Get the length of the array
          * @return Number of elements in the array
          */
        uint32_t length() const {
            v8::Locker locker(m_isolate);
            v8::Isolate::Scope isolate_scope(m_isolate);
            v8::HandleScope handleScope(m_isolate);
            return getLocalArray()->Length();
        }
        /**
          * @brief Get element at specified index with type conversion
          * @tparam T Target C++ type
          * @param index Array index
          * @return Converted value of type T
          * @details Automatically converts JavaScript value to requested C++ type
          */
        template<typename T>
        T get(uint32_t index) const;
        /**
        * @brief Set element at specified index
        * @tparam T Source C++ type
        * @param index Array index
        * @param value Value to set
        * @return true if successful, false otherwise
        * @details Automatically converts C++ value to JavaScript value
        */
        template<typename T>
        bool set(uint32_t index, const T& value) {
            v8::Locker locker(m_isolate);
            v8::Isolate::Scope isolate_scope(m_isolate);
            v8::HandleScope handleScope(m_isolate);
            v8::Local<v8::Context> context = m_isolate->GetCurrentContext();
            v8::Local<v8::Array> arr = getLocalArray();

            v8::Local<v8::Value> jsValue = convertToJS(*m_env, value);
            return arr->Set(context, index, jsValue).FromMaybe(false);
        }
        /**
          * @brief Add element to the end of the array
          * @tparam T Source C++ type
          * @param value Value to add
          * @return true if successful, false otherwise
          * @details Equivalent to JavaScript array.push()
          */
        template<typename T>
        bool push(const T& value) {
            uint32_t currentLength = length();
            return set(currentLength, value);
        }

        class ElementProxy {
        private:
            const Array& m_jsArray;
            uint32_t m_index;

        public:
            ElementProxy(const Array& jsArray, uint32_t index)
                : m_jsArray(jsArray), m_index(index) {}

            template<typename T>
            operator T() const {
                return m_jsArray.get<T>(m_index);
            }

            template<typename T>
            ElementProxy& operator=(const T& value) {
                const_cast<Array&>(m_jsArray).set(m_index, value);
                return *this;
            }
        };
        /**
          * @brief Array subscript operator
          * @param index Array index
          * @return ElementProxy for the specified index
          * @details Enables natural array syntax: arr[0] = value; int x = arr[0];
          */
        ElementProxy operator[](uint32_t index) const {
            return ElementProxy(*this, index);
        }
        /**
          * @brief Check if index is valid for this array
          * @param index Index to check
          * @return true if index is within array bounds, false otherwise
          */
        bool hasIndex(uint32_t index) const {
            return index < length();
        }
    };

} // namespace FCT::JS
#endif //JSARRAY_H
