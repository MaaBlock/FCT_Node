#ifndef JSANY_HPP
#define JSANY_HPP

#include "JSAny.h"
#include "ConvertFrom.h"
#include "ConvertTo.h"
#include <stdexcept>

namespace FCT::JS {
    
    template<typename T>
    T Any::as() const {
        if (m_value.IsEmpty()) {
            return T{};
        }
        v8::Locker locker(m_isolate);
        v8::HandleScope scope(m_isolate);
        return convertFromJS<T>(*m_env, getValue());
    }
    
    template<typename T>
    T Any::to() const {
        if (m_value.IsEmpty()) {
            throw std::runtime_error("Cannot convert empty Any to target type");
        }
        v8::Locker locker(m_isolate);
        v8::HandleScope scope(m_isolate);
        return convertFromJS<T>(*m_env, getValue());
    }
    
    // convertToJS specializations for Any
    template<>
    inline v8::Local<v8::Value> convertToJS<Any>(NodeEnvironment& env, const Any& arg) {
        return arg.value();
    }
    
} // namespace FCT::JS

#endif // JSANY_HPP